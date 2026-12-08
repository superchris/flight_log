defmodule FlightLog.Repo.Migrations.CreateAircraftModels do
  use Ecto.Migration

  def change do
    create table(:aircraft_models) do
      add :make, :string, null: false
      add :model, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:aircraft_models, [:make, :model])
  end
end
