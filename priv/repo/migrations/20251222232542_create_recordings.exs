defmodule CallRecorder.Repo.Migrations.CreateRecordings do
  use Ecto.Migration

  def change do
    create table(:recordings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :recording_sid, :string, null: false
      add :call_id, references(:calls, type: :binary_id, on_delete: :delete_all)
      add :recording_url, :text
      add :local_path, :string
      add :duration, :integer
      add :status, :string, default: "pending"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:recordings, [:recording_sid])
    create index(:recordings, [:call_id])
  end
end
