defmodule CallRecorderWeb.TwilioVoiceController do
  use CallRecorderWeb, :controller

  alias CallRecorder.Calls
  alias CallRecorder.Workers.DownloadRecordingWorker

  require Logger

  @doc """
  POST /twilio/voice/inbound
  Handle incoming call - return TwiML to record the call
  """
  def inbound(conn, params) do
    call_sid = params["CallSid"]
    from = params["From"]
    to = params["To"]

    # Log without sensitive data
    Logger.info("Inbound call received",
      call_sid: call_sid,
      from: mask_phone(from),
      to: mask_phone(to)
    )

    # Lightweight: DB upsert only, no external API calls
    {:ok, _call} =
      Calls.upsert_call_by_call_sid(%{
        call_sid: call_sid,
        from_number: from,
        to_number: to,
        status: "recording",
        direction: "inbound"
      })

    # Build callback URL
    callback_url = build_callback_url(conn)

    # Return TwiML (Japanese guidance)
    twiml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <Response>
      <Say language="ja-JP">通話を録音しています。</Say>
      <Record
        recordingStatusCallback="#{callback_url}"
        recordingStatusCallbackMethod="POST"
        maxLength="3600"
        transcribe="false"
      />
      <Say language="ja-JP">ありがとうございました。</Say>
    </Response>
    """

    conn
    |> put_resp_content_type("application/xml")
    |> send_resp(200, twiml)
  end

  @doc """
  POST /twilio/voice/recording_status
  Handle recording completion - upsert recording and enqueue download job
  """
  def recording_status(conn, params) do
    recording_sid = params["RecordingSid"]
    call_sid = params["CallSid"]
    recording_url = params["RecordingUrl"]
    duration = params["RecordingDuration"]
    recording_status = params["RecordingStatus"]

    Logger.info("Recording status received",
      recording_sid: recording_sid,
      call_sid: call_sid,
      status: recording_status
    )

    # Only process completed recordings
    if recording_status == "completed" do
      # Get or create the call (idempotent)
      {:ok, call} = Calls.upsert_call_by_call_sid(%{call_sid: call_sid})

      # Upsert recording (idempotent)
      {:ok, recording} =
        Calls.upsert_recording_by_recording_sid(%{
          recording_sid: recording_sid,
          call_id: call.id,
          recording_url: recording_url,
          duration: parse_integer(duration),
          status: "pending_download"
        })

      # Enqueue download job (Oban handles deduplication via unique constraint)
      %{recording_id: recording.id}
      |> DownloadRecordingWorker.new(unique: [period: 300])
      |> Oban.insert()

      Logger.info("Enqueued download job", recording_id: recording.id)
    end

    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, "OK")
  end

  # Build the recording status callback URL
  defp build_callback_url(_conn) do
    endpoint_config = Application.get_env(:call_recorder, CallRecorderWeb.Endpoint)
    url_config = endpoint_config[:url] || []

    host = url_config[:host] || "localhost"
    port = url_config[:port]
    scheme = url_config[:scheme] || "http"

    port_suffix =
      case {scheme, port} do
        {"https", 443} -> ""
        {"http", 80} -> ""
        {_, nil} -> ""
        {_, p} -> ":#{p}"
      end

    "#{scheme}://#{host}#{port_suffix}/twilio/voice/recording_status"
  end

  # Mask phone number for logging (keep last 4 digits)
  defp mask_phone(nil), do: "unknown"
  defp mask_phone(phone) when byte_size(phone) <= 4, do: "****"

  defp mask_phone(phone) do
    masked_part = String.duplicate("*", max(byte_size(phone) - 4, 0))
    last_four = String.slice(phone, -4..-1)
    masked_part <> last_four
  end

  defp parse_integer(nil), do: 0
  defp parse_integer(""), do: 0

  defp parse_integer(str) when is_binary(str) do
    case Integer.parse(str) do
      {n, _} -> n
      :error -> 0
    end
  end

  defp parse_integer(n) when is_integer(n), do: n
end
