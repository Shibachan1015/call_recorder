defmodule CallRecorder.Repo.Migrations.CreateTranscripts do
  use Ecto.Migration

  def change do
    create table(:transcripts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :call_id, references(:calls, type: :binary_id, on_delete: :delete_all), null: false
      add :full_text, :text
      add :confidence, :float
      add :language, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:transcripts, [:call_id])
  end
end
