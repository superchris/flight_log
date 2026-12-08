defmodule FlightLog.Airplanes.AircraftCatalogTest do
  use ExUnit.Case, async: true

  alias FlightLog.Airplanes.AircraftCatalog

  @moduletag :tmp_dir

  test "read!/1 returns the entries written by write!/2", %{tmp_dir: tmp_dir} do
    path = Path.join(tmp_dir, "catalog.csv")
    entries = [%{make: "Cessna", model: "172S"}, %{make: "Piper", model: "PA-28-161"}]

    AircraftCatalog.write!(entries, path)

    assert AircraftCatalog.read!(path) == entries
  end

  test "read!/1 handles CRLF line endings and blank lines", %{tmp_dir: tmp_dir} do
    path = Path.join(tmp_dir, "catalog.tsv")
    File.write!(path, "make\tmodel\r\nCessna\t172S\r\n\r\nPiper\tPA-28-161\r\n")

    assert AircraftCatalog.read!(path) == [
             %{make: "Cessna", model: "172S"},
             %{make: "Piper", model: "PA-28-161"}
           ]
  end
end
