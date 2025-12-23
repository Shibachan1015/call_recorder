defmodule CallRecorder.CallsTest do
  use CallRecorder.DataCase, async: true

  alias CallRecorder.Calls
  import CallRecorder.CallsFixtures

  describe "list_calls/1" do
    test "returns all calls" do
      call1 = call_fixture()
      call2 = call_fixture()

      calls = Calls.list_calls()
      assert length(calls) == 2
      call_ids = Enum.map(calls, & &1.id)
      assert call1.id in call_ids
      assert call2.id in call_ids
    end

    test "respects limit option" do
      for _ <- 1..5, do: call_fixture()

      calls = Calls.list_calls(limit: 2)
      assert length(calls) == 2
    end
  end

  describe "list_calls_filtered/1" do
    test "filters by phone number (from_number)" do
      call1 = call_fixture(%{from_number: "+81901111111"})
      _call2 = call_fixture(%{from_number: "+81902222222"})

      calls = Calls.list_calls_filtered(%{phone_number: "1111"})
      assert length(calls) == 1
      assert hd(calls).id == call1.id
    end

    test "filters by phone number (to_number)" do
      call1 = call_fixture(%{to_number: "+81801111111"})
      _call2 = call_fixture(%{to_number: "+81802222222"})

      calls = Calls.list_calls_filtered(%{phone_number: "1111"})
      assert length(calls) == 1
      assert hd(calls).id == call1.id
    end

    test "filters by status" do
      call1 = call_fixture(%{status: "completed"})
      _call2 = call_fixture(%{status: "pending"})

      calls = Calls.list_calls_filtered(%{status: "completed"})
      assert length(calls) == 1
      assert hd(calls).id == call1.id
    end

    test "returns all calls with empty filters" do
      call_fixture()
      call_fixture()

      calls = Calls.list_calls_filtered(%{phone_number: "", status: ""})
      assert length(calls) == 2
    end

    test "searches in transcript text" do
      call = call_fixture()
      transcript_fixture(call, %{full_text: "特定のキーワードを含む文字起こし"})
      _other_call = call_fixture()

      calls = Calls.list_calls_filtered(%{search_text: "特定のキーワード"})
      assert length(calls) == 1
      assert hd(calls).id == call.id
    end

    test "searches in summary text" do
      call = call_fixture()
      summary_fixture(call, %{summary_text: "重要な要約テキスト"})
      _other_call = call_fixture()

      calls = Calls.list_calls_filtered(%{search_text: "重要な要約"})
      assert length(calls) == 1
      assert hd(calls).id == call.id
    end
  end

  describe "get_call_statistics/0" do
    test "returns correct statistics" do
      call_fixture(%{status: "completed"})
      call_fixture(%{status: "completed"})
      call_fixture(%{status: "pending"})
      call_fixture(%{status: "failed"})

      stats = Calls.get_call_statistics()

      assert stats.total == 4
      assert stats.completed == 2
      assert stats.pending == 1
      assert stats.failed == 1
    end

    test "counts all failed statuses" do
      call_fixture(%{status: "failed"})
      call_fixture(%{status: "download_failed"})
      call_fixture(%{status: "transcription_failed"})
      call_fixture(%{status: "summarization_failed"})

      stats = Calls.get_call_statistics()

      assert stats.failed == 4
    end

    test "returns zeros when no calls exist" do
      stats = Calls.get_call_statistics()

      assert stats.total == 0
      assert stats.completed == 0
      assert stats.pending == 0
      assert stats.failed == 0
    end
  end

  describe "recent_calls/1" do
    test "returns limited recent calls" do
      for _ <- 1..10, do: call_fixture()

      recent = Calls.recent_calls(5)
      assert length(recent) == 5
    end

    test "returns all requested calls" do
      call1 = call_fixture()
      call2 = call_fixture()

      recent = Calls.recent_calls(10)
      assert length(recent) == 2
      call_ids = Enum.map(recent, & &1.id)
      assert call1.id in call_ids
      assert call2.id in call_ids
    end
  end

  describe "upsert_call_by_call_sid/1" do
    test "creates a new call" do
      attrs = %{call_sid: "CA123", from_number: "+81901234567"}

      assert {:ok, call} = Calls.upsert_call_by_call_sid(attrs)
      assert call.call_sid == "CA123"
    end

    test "updates existing call by call_sid" do
      call = call_fixture(%{call_sid: "CA123", status: "pending"})

      attrs = %{call_sid: "CA123", status: "completed"}
      assert {:ok, updated} = Calls.upsert_call_by_call_sid(attrs)

      assert updated.id == call.id
      assert updated.status == "completed"
    end
  end

  describe "get_call_with_details!/1" do
    test "returns call with preloaded associations" do
      call = call_fixture()
      recording_fixture(call)
      transcript_fixture(call)
      summary_fixture(call)

      result = Calls.get_call_with_details!(call.id)

      assert result.id == call.id
      assert length(result.recordings) == 1
      assert result.transcript != nil
      assert result.summary != nil
    end
  end
end
