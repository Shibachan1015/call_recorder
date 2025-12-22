defmodule CallRecorder.Repo.Migrations.CreateSummaries do
  use Ecto.Migration

  def change do
    create table(:summaries, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :call_id, references(:calls, type: :binary_id, on_delete: :delete_all), null: false
      add :summary_text, :text
      add :actions_json, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    create unique_index(:summaries, [:call_id])
  end
end
