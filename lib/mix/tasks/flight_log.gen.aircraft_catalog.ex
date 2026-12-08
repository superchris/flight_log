defmodule Mix.Tasks.FlightLog.Gen.AircraftCatalog do
  @shortdoc "Generates the aircraft make/model catalog from FAA registry data"

  @moduledoc """
  Regenerates `priv/repo/data/aircraft_catalog.tsv` from the FAA Releasable
  Aircraft Database.

  Download and unzip https://registry.faa.gov/database/ReleasableAircraft.zip,
  then pass the extracted `ACFTREF.txt` and `MASTER.txt`:

      mix flight_log.gen.aircraft_catalog path/to/ACFTREF.txt path/to/MASTER.txt

  An optional third argument overrides the output path. Deploys load the
  committed file into the database via
  `FlightLog.Release.load_aircraft_catalog/0`; in development it is loaded by
  `priv/repo/seeds.exs`.
  """
  use Mix.Task

  alias FlightLog.Airplanes.AircraftCatalog
  alias FlightLog.Airplanes.FaaRegistry

  @default_output "priv/repo/data/aircraft_catalog.tsv"

  @impl Mix.Task
  def run(args) do
    {reference_path, master_path, output_path} =
      case args do
        [reference, master] ->
          {reference, master, @default_output}

        [reference, master, output] ->
          {reference, master, output}

        _ ->
          Mix.raise("usage: mix flight_log.gen.aircraft_catalog ACFTREF.txt MASTER.txt [OUTPUT]")
      end

    entries = FaaRegistry.build_catalog(File.stream!(reference_path), File.stream!(master_path))
    AircraftCatalog.write!(entries, output_path)

    Mix.shell().info("Wrote #{length(entries)} aircraft models to #{output_path}")
  end
end
