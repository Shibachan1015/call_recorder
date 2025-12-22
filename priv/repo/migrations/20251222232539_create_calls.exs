defmodule CallRecorder.Repo.Migrations.CreateCalls do
  use Ecto.Migration

  def change do
    create table(:calls, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :call_sid, :string, null: false
      add :from_number, :string
      add :to_number, :string
      add :status, :string, default: "pending"
      add :direction, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:calls, [:call_sid])
    create index(:calls, [:status])
    create index(:calls, [:inserted_at])
  end
end
