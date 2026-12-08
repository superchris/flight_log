defmodule FlightLog.Airplanes.AircraftCatalog do
  @moduledoc """
  Reads and writes the committed aircraft catalog file, a tab-separated list
  of makes and models generated from FAA registry data by
  `mix flight_log.gen.aircraft_catalog`.
  """

  @header "make\tmodel"

  @doc """
  Path to the catalog file shipped in the application's priv directory.
  """
  def path, do: Application.app_dir(:flight_log, "priv/repo/data/aircraft_catalog.tsv")

  def write!(entries, path) do
    lines = Enum.map(entries, fn %{make: make, model: model} -> [make, "\t", model, "\n"] end)

    File.mkdir_p!(Path.dirname(path))
    File.write!(path, [@header, "\n" | lines])
  end

  def read!(path) do
    path
    |> File.stream!()
    |> Stream.drop(1)
    |> Stream.map(&String.trim_trailing(&1, "\n"))
    |> Stream.map(&String.trim_trailing(&1, "\r"))
    |> Stream.reject(&(&1 == ""))
    |> Enum.map(fn line ->
      [make, model] = String.split(line, "\t")
      %{make: make, model: model}
    end)
  end
end
