defmodule FlightLog.ReleaseTest do
  use FlightLog.DataCase

  alias FlightLog.Airplanes

  test "load_aircraft_catalog/0 loads the committed aircraft catalog" do
    FlightLog.Release.load_aircraft_catalog()

    assert "Piper" in Airplanes.list_aircraft_makes()
    assert "PA-28-161" in Airplanes.list_aircraft_models("Piper")
  end
end
