defmodule CallRecorder.Workers.TranscribeWorker do
  @moduledoc """
  Transcribes audio files using OpenAI Whisper API.
  Enqueues SummarizeWorker upon success.
  """

  use Oban.Worker, queue: :transcriptions, max_attempts: 3

  alias CallRecorder.Calls
  alias CallRecorder.Workers.SummarizeWorker

  require Logger

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"recording_id" => recording_id}}) do
    recording =
      Calls.get_recording!(recording_id)
      |> CallRecorder.Repo.preload(:call)

    call = recording.call

    Logger.info("Starting transcription", call_id: call.id, recording_id: recording_id)

    # Update call status
    {:ok, _} = Calls.update_call_status(call.id, "transcribing")

    case transcribe_audio(recording.local_path) do
      {:ok, transcript_text, confidence} ->
        # Save transcript
        {:ok, _transcript} =
          Calls.upsert_transcript_by_call_id(%{
            call_id: call.id,
            full_text: transcript_text,
            confidence: confidence,
            language: "ja"
          })

        Logger.info("Transcription completed", call_id: call.id)

        # Enqueue summarization
        %{call_id: call.id}
        |> SummarizeWorker.new(unique: [period: 300])
        |> Oban.insert()

        :ok

      {:error, reason} ->
        Logger.error("Transcription failed", call_id: call.id, reason: inspect(reason))
        Calls.update_call_status(call.id, "transcription_failed")
        {:error, reason}
    end
  end

  defp transcribe_audio(local_path) do
    api_key = Application.get_env(:call_recorder, :openai)[:api_key]

    unless api_key do
      {:error, "OPENAI_API_KEY not configured"}
    else
      # Read audio file
      audio_binary = File.read!(local_path)
      filename = Path.basename(local_path)

      # Build multipart form
      form =
        {:multipart,
         [
           {:file, audio_binary,
            {"form-data", [name: "file", filename: filename]},
            [{"content-type", "audio/wav"}]},
           {"model", "whisper-1"},
           {"response_format", "verbose_json"},
           {"language", "ja"}
         ]}

      case Req.post(
             "https://api.openai.com/v1/audio/transcriptions",
             headers: [{"authorization", "Bearer #{api_key}"}],
             body: form,
             receive_timeout: 120_000
           ) do
        {:ok, %Req.Response{status: 200, body: body}} ->
          text = body["text"]

          # Calculate average confidence from segments
          segments = body["segments"] || []

          avg_confidence =
            if length(segments) > 0 do
              probs =
                segments
                |> Enum.map(& &1["avg_logprob"])
                |> Enum.reject(&is_nil/1)

              if length(probs) > 0 do
                Enum.sum(probs) / length(probs)
              else
                nil
              end
            else
              nil
            end

          {:ok, text, avg_confidence}

        {:ok, %Req.Response{status: status, body: body}} ->
          {:error, "OpenAI API error #{status}: #{inspect(body)}"}

        {:error, exception} ->
          {:error, Exception.message(exception)}
      end
    end
  end
end
