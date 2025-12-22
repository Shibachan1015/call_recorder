defmodule CallRecorder.Calls.Call do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "calls" do
    field :call_sid, :string
    field :from_number, :string
    field :to_number, :string
    field :status, :string, default: "pending"
    field :direction, :string

    has_many :recordings, CallRecorder.Calls.Recording
    has_one :transcript, CallRecorder.Calls.Transcript
    has_one :summary, CallRecorder.Calls.Summary

    timestamps(type: :utc_datetime)
  end

  @statuses ~w(pending recording transcribing summarizing completed failed
               download_failed transcription_failed summarization_failed)

  def changeset(call, attrs) do
    call
    |> cast(attrs, [:call_sid, :from_number, :to_number, :status, :direction])
    |> validate_required([:call_sid])
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint(:call_sid)
  end
end
