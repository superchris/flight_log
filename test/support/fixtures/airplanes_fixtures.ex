defmodule FlightLog.AirplanesFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `FlightLog.Airplanes` context.
  """

  import FlightLog.AccountsFixtures

  @doc """
  Load a small aircraft make/model catalog.
  """
  def aircraft_catalog_fixture do
    {:ok, _count} =
      FlightLog.Airplanes.load_aircraft_catalog([
        %{make: "Cessna", model: "172S"},
        %{make: "Cessna", model: "182T"},
        %{make: "Piper", model: "PA-28-161"},
        %{make: "Piper", model: "PA-28-181"}
      ])

    :ok
  end

  @doc """
  Generate a airplane.
  """
  def airplane_fixture(attrs \\ %{}) do
    pilot = attrs[:pilot] || pilot_fixture()

    {:ok, airplane} =
      attrs
      |> Map.drop([:pilot])
      |> Enum.into(%{
        initial_hobbs_reading: "120.5",
        make: "some make",
        model: "some model",
        tail_number: "some tail_number",
        year: 42
      })
      |> FlightLog.Airplanes.create_airplane()

    {:ok, _airplane} = FlightLog.Airplanes.add_pilot_to_airplane(airplane, pilot)
    # Return fresh airplane without preloaded associations for consistent test comparisons
    FlightLog.Airplanes.get_airplane!(airplane.id)
  end
end
