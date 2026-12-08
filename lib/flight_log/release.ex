defmodule FlightLog.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed.
  """
  @app :flight_log

  alias FlightLog.Airplanes
  alias FlightLog.Airplanes.AircraftCatalog

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  @doc """
  Loads the aircraft makes and models shipped in priv into the database.
  Entries no longer in the file are removed, and the load is safe to run on
  every deploy.
  """
  def load_aircraft_catalog do
    load_app()

    entries = AircraftCatalog.read!(AircraftCatalog.path())

    {:ok, {:ok, count}, _} =
      Ecto.Migrator.with_repo(FlightLog.Repo, fn _repo ->
        Airplanes.load_aircraft_catalog(entries)
      end)

    IO.puts("Loaded #{count} new aircraft models")
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
