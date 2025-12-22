defmodule CallRecorder.Calls.Transcript do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "transcripts" do
    field :full_text, :string
    field :confidence, :float
    field :language, :string

    belongs_to :call, CallRecorder.Calls.Call

    timestamps(type: :utc_datetime)
  end

  def changeset(transcript, attrs) do
    transcript
    |> cast(attrs, [:call_id, :full_text, :confidence, :language])
    |> validate_required([:call_id])
    |> unique_constraint(:call_id)
    |> foreign_key_constraint(:call_id)
  end
end
