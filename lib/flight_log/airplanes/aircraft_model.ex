defmodule FlightLog.Airplanes.AircraftModel do
  @moduledoc """
  A general aviation make and model from the FAA aircraft registry, used to
  populate the airplane form's make and model choices.
  """
  use Ecto.Schema

  schema "aircraft_models" do
    field :make, :string
    field :model, :string

    timestamps(type: :utc_datetime)
  end
end
