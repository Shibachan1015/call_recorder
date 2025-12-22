defmodule CallRecorder.Calls.Summary do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "summaries" do
    field :summary_text, :string
    field :actions_json, :map, default: %{}

    belongs_to :call, CallRecorder.Calls.Call

    timestamps(type: :utc_datetime)
  end

  def changeset(summary, attrs) do
    summary
    |> cast(attrs, [:call_id, :summary_text, :actions_json])
    |> validate_required([:call_id])
    |> unique_constraint(:call_id)
    |> foreign_key_constraint(:call_id)
  end
end
