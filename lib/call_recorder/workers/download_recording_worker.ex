defmodule CallRecorder.Workers.DownloadRecordingWorker do
  @moduledoc """
  Downloads recording files from Twilio and saves locally.
  Enqueues TranscribeWorker upon success.
  """

  use Oban.Worker, queue: :downloads, max_attempts: 3

  alias CallRecorder.Calls
  alias CallRecorder.Workers.TranscribeWorker

  require Logger

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"recording_id" => recording_id}}) do
    recording = Calls.get_recording!(recording_id)

    Logger.info("Starting download", recording_id: recording_id)

    # Update status
    {:ok, recording} = Calls.update_recording(recording, %{status: "downloading"})

    case download_recording(recording) do
      {:ok, local_path} ->
        # Update recording with local path
        {:ok, recording} =
          Calls.update_recording(recording, %{
            local_path: local_path,
            status: "downloaded"
          })

        Logger.info("Download completed", recording_id: recording_id, path: local_path)

        # Enqueue transcription
        %{recording_id: recording.id}
        |> TranscribeWorker.new(unique: [period: 300])
        |> Oban.insert()

        :ok

      {:error, reason} ->
        Logger.error("Download failed", recording_id: recording_id, reason: inspect(reason))
        Calls.update_recording(recording, %{status: "download_failed"})
        {:error, reason}
    end
  end

  defp download_recording(recording) do
    twilio_config = Application.get_env(:call_recorder, :twilio)
    account_sid = twilio_config[:account_sid]
    auth_token = twilio_config[:auth_token]

    # Construct URL with .wav extension
    url = "#{recording.recording_url}.wav"

    recordings_dir = Application.get_env(:call_recorder, :recordings_dir)
    File.mkdir_p!(recordings_dir)

    local_path = Path.join(recordings_dir, "#{recording.recording_sid}.wav")

    # Build request options
    req_opts =
      if account_sid && auth_token do
        [auth: {account_sid, auth_token}]
      else
        []
      end

    case Req.get(url, req_opts) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        File.write!(local_path, body)
        {:ok, local_path}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{inspect(body)}"}

      {:error, exception} ->
        {:error, Exception.message(exception)}
    end
  end
end
