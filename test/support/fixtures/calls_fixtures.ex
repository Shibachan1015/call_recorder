defmodule CallRecorder.CallsFixtures do
  @moduledoc """
  Test fixtures for Calls context.
  """

  alias CallRecorder.Repo
  alias CallRecorder.Calls.{Call, Recording, Transcript, Summary}

  def unique_call_sid, do: "CA#{System.unique_integer([:positive])}"
  def unique_recording_sid, do: "RE#{System.unique_integer([:positive])}"

  def call_fixture(attrs \\ %{}) do
    {:ok, call} =
      attrs
      |> Enum.into(%{
        call_sid: unique_call_sid(),
        from_number: "+81901234567",
        to_number: "+81801234567",
        status: "completed",
        direction: "inbound"
      })
      |> then(&Call.changeset(%Call{}, &1))
      |> Repo.insert()

    call
  end

  def recording_fixture(call, attrs \\ %{}) do
    {:ok, recording} =
      attrs
      |> Enum.into(%{
        recording_sid: unique_recording_sid(),
        call_id: call.id,
        duration: 120,
        status: "downloaded"
      })
      |> then(&Recording.changeset(%Recording{}, &1))
      |> Repo.insert()

    recording
  end

  def transcript_fixture(call, attrs \\ %{}) do
    {:ok, transcript} =
      attrs
      |> Enum.into(%{
        call_id: call.id,
        full_text: "これはテスト用の文字起こしです。",
        confidence: 0.95,
        language: "ja"
      })
      |> then(&Transcript.changeset(%Transcript{}, &1))
      |> Repo.insert()

    transcript
  end

  def summary_fixture(call, attrs \\ %{}) do
    {:ok, summary} =
      attrs
      |> Enum.into(%{
        call_id: call.id,
        summary_text: "テスト用要約です。",
        actions_json: %{"actions" => ["アクション1", "アクション2"]}
      })
      |> then(&Summary.changeset(%Summary{}, &1))
      |> Repo.insert()

    summary
  end

  def call_with_all_details_fixture(attrs \\ %{}) do
    call = call_fixture(attrs)
    _recording = recording_fixture(call)
    _transcript = transcript_fixture(call)
    _summary = summary_fixture(call)

    CallRecorder.Calls.get_call_with_details!(call.id)
  end
end
