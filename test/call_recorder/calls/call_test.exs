defmodule CallRecorder.Calls.CallTest do
  use CallRecorder.DataCase, async: true

  alias CallRecorder.Calls.Call

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{call_sid: "CA123"}
      changeset = Call.changeset(%Call{}, attrs)

      assert changeset.valid?
    end

    test "invalid without call_sid" do
      changeset = Call.changeset(%Call{}, %{})

      refute changeset.valid?
      assert %{call_sid: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates status inclusion" do
      attrs = %{call_sid: "CA123", status: "invalid_status"}
      changeset = Call.changeset(%Call{}, attrs)

      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "accepts valid statuses" do
      valid_statuses = ~w(
        pending recording transcribing summarizing completed
        failed download_failed transcription_failed summarization_failed
      )

      for status <- valid_statuses do
        attrs = %{call_sid: "CA_#{status}", status: status}
        changeset = Call.changeset(%Call{}, attrs)

        assert changeset.valid?, "Expected status '#{status}' to be valid"
      end
    end

    test "accepts optional fields" do
      attrs = %{
        call_sid: "CA123",
        from_number: "+81901234567",
        to_number: "+81801234567",
        direction: "inbound"
      }

      changeset = Call.changeset(%Call{}, attrs)

      assert changeset.valid?
      assert get_change(changeset, :from_number) == "+81901234567"
      assert get_change(changeset, :to_number) == "+81801234567"
      assert get_change(changeset, :direction) == "inbound"
    end

    test "sets default status to pending" do
      attrs = %{call_sid: "CA123"}
      changeset = Call.changeset(%Call{}, attrs)

      assert changeset.valid?
    end
  end
end
