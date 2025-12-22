defmodule CallRecorder.Calls.Recording do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "recordings" do
    field :recording_sid, :string
    field :recording_url, :string
    field :local_path, :string
    field :duration, :integer
    field :status, :string, default: "pending"

    belongs_to :call, CallRecorder.Calls.Call

    timestamps(type: :utc_datetime)
  end

  @statuses ~w(pending pending_download downloading downloaded download_failed)

  def changeset(recording, attrs) do
    recording
    |> cast(attrs, [:recording_sid, :call_id, :recording_url, :local_path, :duration, :status])
    |> validate_required([:recording_sid])
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint(:recording_sid)
    |> foreign_key_constraint(:call_id)
  end
end
