defmodule FlightLog.Airplanes do
  @moduledoc """
  The Airplanes context.
  """

  import Ecto.Query, warn: false
  alias FlightLog.Repo

  alias FlightLog.Airplanes.AircraftModel
  alias FlightLog.Airplanes.Airplane

  @doc """
  Returns the list of airplanes.

  ## Examples

      iex> list_airplanes()
      [%Airplane{}, ...]

  """
  def list_airplanes do
    Repo.all(Airplane)
  end

  @doc """
  Gets a single airplane.

  Raises `Ecto.NoResultsError` if the Airplane does not exist.

  ## Examples

      iex> get_airplane!(123)
      %Airplane{}

      iex> get_airplane!(456)
      ** (Ecto.NoResultsError)

  """
  def get_airplane!(id), do: Repo.get!(Airplane, id)

  @doc """
  Gets a single airplane by tail number.

  Returns `{:ok, airplane}` if found, `{:error, :not_found}` if not found.

  ## Examples

      iex> get_airplane_by_tail_number("N12345")
      {:ok, %Airplane{}}

      iex> get_airplane_by_tail_number("INVALID")
      {:error, :not_found}

  """
  def get_airplane_by_tail_number(tail_number) when is_binary(tail_number) do
    case Repo.get_by(Airplane, tail_number: tail_number) do
      nil -> {:error, :not_found}
      airplane -> {:ok, airplane}
    end
  end

  @doc """
  Creates a airplane.

  ## Examples

      iex> create_airplane(%{field: value})
      {:ok, %Airplane{}}

      iex> create_airplane(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_airplane(attrs \\ %{}) do
    %Airplane{}
    |> Airplane.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a airplane.

  ## Examples

      iex> update_airplane(airplane, %{field: new_value})
      {:ok, %Airplane{}}

      iex> update_airplane(airplane, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_airplane(%Airplane{} = airplane, attrs) do
    airplane
    |> Airplane.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a airplane.

  ## Examples

      iex> delete_airplane(airplane)
      {:ok, %Airplane{}}

      iex> delete_airplane(airplane)
      {:error, %Ecto.Changeset{}}

  """
  def delete_airplane(%Airplane{} = airplane) do
    Repo.delete(airplane)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking airplane changes.

  ## Examples

      iex> change_airplane(airplane)
      %Ecto.Changeset{data: %Airplane{}}

  """
  def change_airplane(%Airplane{} = airplane, attrs \\ %{}) do
    Airplane.changeset(airplane, attrs)
  end

  @doc """
  Associates a pilot with an airplane.

  ## Examples

      iex> add_pilot_to_airplane(airplane, pilot)
      {:ok, %Airplane{}}

  """
  def add_pilot_to_airplane(%Airplane{} = airplane, %FlightLog.Accounts.Pilot{} = pilot) do
    airplane = Repo.preload(airplane, :pilots)

    airplane
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.put_assoc(:pilots, [pilot | airplane.pilots])
    |> Repo.update()
  end

  @doc """
  Removes a pilot from an airplane.

  ## Examples

      iex> remove_pilot_from_airplane(airplane, pilot)
      {:ok, %Airplane{}}

  """
  def remove_pilot_from_airplane(%Airplane{} = airplane, %FlightLog.Accounts.Pilot{} = pilot) do
    airplane = Repo.preload(airplane, :pilots)

    airplane
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.put_assoc(:pilots, Enum.reject(airplane.pilots, &(&1.id == pilot.id)))
    |> Repo.update()
  end

  @doc """
  Lists all airplanes for a given pilot.

  ## Examples

      iex> list_airplanes_for_pilot(pilot)
      [%Airplane{}, ...]

  """
  def list_airplanes_for_pilot(%FlightLog.Accounts.Pilot{} = pilot) do
    pilot
    |> Repo.preload(:airplanes)
    |> Map.get(:airplanes)
  end

  @doc """
  Gets the first airplane for a given pilot.

  Returns `{:ok, airplane}` if the pilot has at least one airplane,
  or `{:error, :no_airplanes}` if the pilot has no airplanes.

  ## Examples

      iex> get_first_airplane_for_pilot(pilot)
      {:ok, %Airplane{}}

      iex> get_first_airplane_for_pilot(pilot_with_no_airplanes)
      {:error, :no_airplanes}

  """
  def get_first_airplane_for_pilot(%FlightLog.Accounts.Pilot{} = pilot) do
    case list_airplanes_for_pilot(pilot) do
      [airplane | _] -> {:ok, airplane}
      [] -> {:error, :no_airplanes}
    end
  end

  @doc """
  Gets a single airplane if the pilot is authorized to access it.

  Returns `{:ok, airplane}` if the pilot is associated with the airplane,
  or `{:error, :not_authorized}` if not.

  ## Examples

      iex> get_airplane_for_pilot(123, pilot)
      {:ok, %Airplane{}}

      iex> get_airplane_for_pilot(456, pilot)
      {:error, :not_authorized}

  """
  def get_airplane_for_pilot(id, %FlightLog.Accounts.Pilot{} = pilot) do
    airplane = Repo.get(Airplane, id)

    with %Airplane{} <- airplane,
         airplane <- Repo.preload(airplane, :pilots),
         true <- Enum.any?(airplane.pilots, &(&1.id == pilot.id)) do
      {:ok, airplane}
    else
      nil -> {:error, :not_found}
      false -> {:error, :not_authorized}
    end
  end

  @doc """
  Returns the distinct makes in the aircraft catalog, alphabetically.

  ## Examples

      iex> list_aircraft_makes()
      ["Cessna", "Piper", ...]

  """
  def list_aircraft_makes do
    AircraftModel
    |> group_by(:make)
    |> order_by([m], fragment("lower(?)", m.make))
    |> select([m], m.make)
    |> Repo.all()
  end

  @doc """
  Returns the catalog models for the given make, alphabetically.

  ## Examples

      iex> list_aircraft_models("Piper")
      ["PA-28-161", "PA-28-181", ...]

  """
  def list_aircraft_models(make) do
    AircraftModel
    |> where(make: ^make)
    |> order_by(:model)
    |> select([m], m.model)
    |> Repo.all()
  end

  @doc """
  Makes the aircraft catalog match the given make/model entries, inserting
  new ones and deleting those no longer listed.

  Returns `{:ok, inserted_count}`.

  ## Examples

      iex> load_aircraft_catalog([%{make: "Piper", model: "PA-28-161"}])
      {:ok, 1}

  """
  def load_aircraft_catalog(entries) do
    now = DateTime.utc_now(:second)
    makes = Enum.map(entries, & &1.make)
    models = Enum.map(entries, & &1.model)

    Repo.transaction(fn ->
      AircraftModel
      |> where(
        [m],
        fragment(
          "(?, ?) NOT IN (SELECT * FROM unnest(?::text[], ?::text[]))",
          m.make,
          m.model,
          ^makes,
          ^models
        )
      )
      |> Repo.delete_all()

      entries
      |> Stream.map(fn %{make: make, model: model} ->
        %{make: make, model: model, inserted_at: now, updated_at: now}
      end)
      |> Stream.chunk_every(1_000)
      |> Enum.reduce(0, fn rows, inserted ->
        {count, _} =
          Repo.insert_all(AircraftModel, rows,
            on_conflict: :nothing,
            conflict_target: [:make, :model]
          )

        inserted + count
      end)
    end)
  end
end
