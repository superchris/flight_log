defmodule FlightLogWeb.AirplaneLive.FormComponent do
  use FlightLogWeb, :live_component

  alias FlightLog.Airplanes

  @other "__other__"

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.header>
        {@title}
        <:subtitle>Use this form to manage airplane records in your database.</:subtitle>
      </.header>

      <.simple_form
        for={@form}
        id="airplane-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
      >
        <.input field={@form[:tail_number]} type="text" label="Tail number" />
        <.input field={@form[:initial_hobbs_reading]} type="number" label="Initial hobbs reading" step="any" />
        <%!-- With "Other" chosen, the text field below owns the value and errors. --%>
        <.input
          field={if @make_other?, do: without_errors(@form[:make]), else: @form[:make]}
          type="select"
          label="Make"
          prompt="Select a make"
          options={@makes ++ [{"Other (not listed)", @other}]}
          value={if @make_other?, do: @other, else: @form[:make].value}
        />
        <.input
          :if={@make_other?}
          field={@form[:make]}
          id="airplane_make_other"
          name="airplane[make_other]"
          type="text"
          label="Other make"
        />
        <.input :if={@make_other?} field={@form[:model]} type="text" label="Model" />
        <.input
          :if={!@make_other?}
          field={if @model_other?, do: without_errors(@form[:model]), else: @form[:model]}
          type="select"
          label="Model"
          prompt="Select a model"
          options={@models ++ [{"Other (not listed)", @other}]}
          value={if @model_other?, do: @other, else: @form[:model].value}
        />
        <.input
          :if={@model_other?}
          field={@form[:model]}
          id="airplane_model_other"
          name="airplane[model_other]"
          type="text"
          label="Other model"
        />
        <.input field={@form[:year]} type="number" label="Year" />
        <:actions>
          <.button phx-disable-with="Saving...">Save Airplane</.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{airplane: airplane} = assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign(other: @other)
     |> assign_new(:makes, &Airplanes.list_aircraft_makes/0)
     |> assign_new(:form, fn ->
       to_form(Airplanes.change_airplane(airplane))
     end)
     |> assign_new_make_and_model_choices(airplane)}
  end

  @impl true
  def handle_event("validate", %{"airplane" => airplane_params}, socket) do
    {socket, airplane_params} = resolve_make_and_model(socket, airplane_params)
    changeset = Airplanes.change_airplane(socket.assigns.airplane, airplane_params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"airplane" => airplane_params}, socket) do
    {socket, airplane_params} = resolve_make_and_model(socket, airplane_params)
    save_airplane(socket, socket.assigns.action, airplane_params)
  end

  defp save_airplane(socket, :edit, airplane_params) do
    case Airplanes.update_airplane(socket.assigns.airplane, airplane_params) do
      {:ok, airplane} ->
        notify_parent({:saved, airplane})

        {:noreply,
         socket
         |> put_flash(:info, "Airplane updated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_airplane(socket, :new, airplane_params) do
    with {:ok, airplane} <- Airplanes.create_airplane(airplane_params),
         {:ok, airplane} <- Airplanes.add_pilot_to_airplane(airplane, socket.assigns.current_pilot) do
      notify_parent({:saved, airplane})

      {:noreply,
       socket
       |> put_flash(:info, "Airplane created successfully")
       |> push_patch(to: socket.assigns.patch)}
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  # Makes and models not in the catalog are entered as text: picking "Other"
  # in a dropdown reveals a text field whose value replaces the dropdown's.
  defp assign_new_make_and_model_choices(%{assigns: %{models: _}} = socket, _airplane),
    do: socket

  defp assign_new_make_and_model_choices(socket, %{make: make, model: model}) do
    make_other? = present?(make) and make not in socket.assigns.makes
    models = if make_other?, do: [], else: models_for(make)

    assign(socket,
      make_other?: make_other?,
      models_make: if(make_other?, do: nil, else: make),
      models: models,
      model_other?: not make_other? and present?(model) and model not in models
    )
  end

  defp resolve_make_and_model(socket, params) do
    make_other? = params["make"] == @other
    params = if make_other?, do: use_other_value(params, "make"), else: params
    models = if make_other?, do: [], else: cached_models_for(socket, params["make"])
    model_other? = not make_other? and params["model"] == @other

    params =
      cond do
        make_other? -> params
        model_other? -> use_other_value(params, "model")
        params["model"] in models -> params
        true -> Map.put(params, "model", "")
      end

    socket =
      assign(socket,
        make_other?: make_other?,
        models_make: params["make"],
        models: models,
        model_other?: model_other?
      )

    {socket, params}
  end

  # Copies the "Other" text field into the real field, carrying over
  # LiveView's untouched-input marker so errors wait until the user types.
  defp use_other_value(params, field) do
    other = field <> "_other"
    params = Map.put(params, field, params[other] || "")

    if Map.has_key?(params, other) and not Map.has_key?(params, "_unused_" <> other),
      do: params,
      else: Map.put(params, "_unused_" <> field, "")
  end

  defp cached_models_for(%{assigns: %{models_make: make, models: models}}, make), do: models
  defp cached_models_for(_socket, make), do: models_for(make)

  defp without_errors(field), do: %{field | errors: []}

  defp models_for(make) do
    if present?(make), do: Airplanes.list_aircraft_models(make), else: []
  end

  defp present?(value), do: value not in [nil, ""]

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
