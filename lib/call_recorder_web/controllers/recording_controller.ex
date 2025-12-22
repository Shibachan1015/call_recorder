defmodule CallRecorderWeb.RecordingController do
  use CallRecorderWeb, :controller

  alias CallRecorder.Calls

  def show(conn, %{"recording_sid" => recording_sid}) do
    recording = Calls.get_recording_by_recording_sid(recording_sid)

    if recording && recording.local_path && File.exists?(recording.local_path) do
      conn
      |> put_resp_content_type("audio/wav")
      |> put_resp_header("content-disposition", "inline; filename=\"#{recording_sid}.wav\"")
      |> send_file(200, recording.local_path)
    else
      conn
      |> put_status(404)
      |> text("Recording not found")
    end
  end
end
