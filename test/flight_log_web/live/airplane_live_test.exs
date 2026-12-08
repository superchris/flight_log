defmodule FlightLogWeb.AirplaneLiveTest do
  use FlightLogWeb.ConnCase

  import Phoenix.LiveViewTest
  import FlightLog.AirplanesFixtures
  import FlightLog.AccountsFixtures

  @create_attrs %{year: 42, make: "Piper", tail_number: "some tail_number", initial_hobbs_reading: "120.5", model: "PA-28-161"}
  @update_attrs %{year: 43, make: "Cessna", tail_number: "some updated tail_number", initial_hobbs_reading: "456.7", model: "182T"}
  @invalid_attrs %{year: nil, make: nil, tail_number: nil, initial_hobbs_reading: nil, model: nil}

  defp create_airplane_for_pilot(%{pilot: pilot}) do
    airplane = airplane_fixture(%{pilot: pilot})
    %{airplane: airplane}
  end

  defp load_aircraft_catalog(_context), do: aircraft_catalog_fixture()

  defp select_make(live, make) do
    live |> form("#airplane-form", airplane: %{make: make}) |> render_change()
  end

  describe "Index" do
    setup [:register_and_log_in_pilot, :create_airplane_for_pilot, :load_aircraft_catalog]

    test "lists all airplanes for logged-in pilot", %{conn: conn, airplane: airplane} do
      {:ok, _index_live, html} = live(conn, ~p"/airplanes")

      assert html =~ "Listing Airplanes"
      assert html =~ airplane.make
    end

    test "does not list airplanes the pilot is not associated with", %{conn: conn} do
      other_pilot = pilot_fixture()
      other_airplane = airplane_fixture(%{pilot: other_pilot, make: "Other Make"})

      {:ok, _index_live, html} = live(conn, ~p"/airplanes")

      refute html =~ other_airplane.make
    end

    test "saves new airplane", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/airplanes")

      assert index_live |> element("a", "Add Aircraft") |> render_click() =~
               "New Airplane"

      assert_patch(index_live, ~p"/airplanes/new")

      assert index_live
             |> form("#airplane-form", airplane: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      select_make(index_live, "Piper")

      assert index_live
             |> form("#airplane-form", airplane: @create_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/airplanes")

      html = render(index_live)
      assert html =~ "Airplane created successfully"
      assert html =~ "Piper PA-28-161"
    end

    test "associates airplane with logged-in pilot when creating", %{conn: conn, pilot: pilot} do
      {:ok, index_live, _html} = live(conn, ~p"/airplanes")

      assert index_live |> element("a", "Add Aircraft") |> render_click() =~
               "New Airplane"

      assert_patch(index_live, ~p"/airplanes/new")

      unique_tail_number = "N#{System.unique_integer([:positive])}"
      create_attrs_with_unique_tail = Map.put(@create_attrs, :tail_number, unique_tail_number)

      select_make(index_live, "Piper")

      assert index_live
             |> form("#airplane-form", airplane: create_attrs_with_unique_tail)
             |> render_submit()

      assert_patch(index_live, ~p"/airplanes")

      html = render(index_live)
      assert html =~ "Airplane created successfully"
      assert html =~ "Piper PA-28-161"

      # Verify the airplane was associated with the logged-in pilot
      {:ok, airplane} = FlightLog.Airplanes.get_airplane_by_tail_number(unique_tail_number)
      airplane_with_pilots = FlightLog.Repo.preload(airplane, :pilots)
      assert Enum.any?(airplane_with_pilots.pilots, &(&1.id == pilot.id))
    end

    test "updates airplane in listing", %{conn: conn, airplane: airplane} do
      {:ok, index_live, _html} = live(conn, ~p"/airplanes")

      assert index_live |> element("#airplanes-#{airplane.id} a[href$='/edit']") |> render_click() =~
               "Edit Airplane"

      assert_patch(index_live, ~p"/airplanes/#{airplane}/edit")

      assert index_live
             |> form("#airplane-form", airplane: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      select_make(index_live, "Cessna")

      assert index_live
             |> form("#airplane-form", airplane: @update_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/airplanes")

      html = render(index_live)
      assert html =~ "Airplane updated successfully"
      assert html =~ "Cessna"
    end

    test "deletes airplane in listing", %{conn: conn, airplane: airplane} do
      {:ok, index_live, _html} = live(conn, ~p"/airplanes")

      assert index_live |> element("#airplanes-#{airplane.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#airplanes-#{airplane.id}")
    end

    test "cannot edit airplane not associated with pilot", %{conn: conn} do
      other_pilot = pilot_fixture()
      other_airplane = airplane_fixture(%{pilot: other_pilot})

      # Navigate directly to the edit URL - should redirect with error
      {:error, {:live_redirect, %{to: "/airplanes", flash: flash}}} =
        live(conn, ~p"/airplanes/#{other_airplane}/edit")

      assert flash["error"] == "You are not authorized to edit this airplane"
    end
  end

  describe "Show" do
    setup [:register_and_log_in_pilot, :create_airplane_for_pilot, :load_aircraft_catalog]

    test "displays airplane", %{conn: conn, airplane: airplane} do
      {:ok, _show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      assert html =~ "Show Airplane"
      assert html =~ airplane.make
    end

    test "updates airplane within modal", %{conn: conn, airplane: airplane} do
      {:ok, show_live, _html} = live(conn, ~p"/airplanes/#{airplane}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit Airplane"

      assert_patch(show_live, ~p"/airplanes/#{airplane}/show/edit")

      assert show_live
             |> form("#airplane-form", airplane: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      select_make(show_live, "Cessna")

      assert show_live
             |> form("#airplane-form", airplane: @update_attrs)
             |> render_submit()

      assert_patch(show_live, ~p"/airplanes/#{airplane}")

      html = render(show_live)
      assert html =~ "Airplane updated successfully"
      assert html =~ "Cessna"
    end

    test "displays costs section", %{conn: conn, airplane: airplane} do
      {:ok, _show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      assert html =~ "Costs"
      assert html =~ "Add Cost"
      assert html =~ "No costs have been added yet"
    end

    test "displays existing costs", %{conn: conn, pilot: pilot} do
      import FlightLog.CostsFixtures
      airplane = airplane_fixture(%{pilot: pilot})
      cost = cost_fixture(airplane: airplane)

      {:ok, _show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      assert html =~ "Costs"
      assert html =~ "Monthly"
      assert html =~ "$#{cost.amount}"
      assert html =~ cost.description
    end

    test "can delete cost", %{conn: conn, pilot: pilot} do
      import FlightLog.CostsFixtures
      airplane = airplane_fixture(%{pilot: pilot})
      cost = cost_fixture(airplane: airplane)

      {:ok, show_live, _html} = live(conn, ~p"/airplanes/#{airplane}")

      assert render(show_live) =~ cost.description

      # Use a more specific selector for the delete button
      assert show_live
             |> element("a[data-confirm]", "Delete")
             |> render_click()

      refute render(show_live) =~ cost.description
      assert render(show_live) =~ "No costs have been added yet"
    end

    test "displays pilots section", %{conn: conn, airplane: airplane} do
      {:ok, _show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      assert html =~ "Pilots"
      # The airplane fixture associates a pilot, so we should see them listed
      assert html =~ "John Doe"
    end

    test "can add a pilot to airplane", %{conn: conn, airplane: airplane} do
      other_pilot = pilot_fixture(first_name: "Jane", last_name: "Smith")

      {:ok, show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      # The airplane already has a pilot from fixture, Jane should be in dropdown
      assert html =~ "Jane Smith"

      show_live
      |> form("form", %{pilot_id: other_pilot.id})
      |> render_change()

      html = render(show_live)
      assert html =~ "Jane Smith (#{other_pilot.email})"
    end

    test "can remove a pilot from airplane", %{conn: conn, airplane: airplane} do
      other_pilot = pilot_fixture(first_name: "Jane", last_name: "Smith")
      {:ok, airplane} = FlightLog.Airplanes.add_pilot_to_airplane(airplane, other_pilot)

      {:ok, show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      # Jane should be in the assigned pilots list
      assert html =~ "Jane Smith (#{other_pilot.email})"
      # And should have a remove button
      assert has_element?(show_live, "[data-test-id=remove-pilot-#{other_pilot.id}]")

      # Trigger the remove_pilot event directly
      show_live
      |> render_click("remove_pilot", %{"pilot_id" => other_pilot.id})

      # Jane should no longer be in the assigned pilots list
      refute has_element?(show_live, "[data-test-id=remove-pilot-#{other_pilot.id}]")
    end

    test "available pilots dropdown excludes already assigned pilots", %{conn: conn, airplane: airplane} do
      pilot1 = pilot_fixture(first_name: "Pilot", last_name: "One")
      pilot2 = pilot_fixture(first_name: "Pilot", last_name: "Two")
      {:ok, airplane} = FlightLog.Airplanes.add_pilot_to_airplane(airplane, pilot1)

      {:ok, _show_live, html} = live(conn, ~p"/airplanes/#{airplane}")

      # pilot1 should be in the assigned list, not dropdown
      assert html =~ "Pilot One (#{pilot1.email})"
      # pilot2 should be in the dropdown as an option
      assert html =~ "<option value=\"#{pilot2.id}\">"
      # pilot1 should not be in the dropdown
      refute html =~ "<option value=\"#{pilot1.id}\">"
    end

    test "cannot view airplane not associated with pilot", %{conn: conn} do
      other_pilot = pilot_fixture()
      other_airplane = airplane_fixture(%{pilot: other_pilot})

      # Should be redirected with an error
      {:error, {:live_redirect, %{to: "/airplanes", flash: flash}}} =
        live(conn, ~p"/airplanes/#{other_airplane}")

      assert flash["error"] == "You are not authorized to view this airplane"
    end
  end

  describe "make and model selection" do
    setup [:register_and_log_in_pilot, :load_aircraft_catalog]

    @make_select "#airplane-form select[name='airplane[make]']"
    @model_select "#airplane-form select[name='airplane[model]']"

    test "offers catalog makes in a dropdown", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      assert has_element?(live, "#{@make_select} option[value='Cessna']")
      assert has_element?(live, "#{@make_select} option[value='Piper']")
    end

    test "offers the selected make's models in a dropdown", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      select_make(live, "Piper")

      assert has_element?(live, "#{@model_select} option[value='PA-28-161']")
      assert has_element?(live, "#{@model_select} option[value='PA-28-181']")
      refute has_element?(live, "#{@model_select} option[value='172S']")
    end

    test "saves a make and model typed in when the make is not listed", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      select_make(live, "__other__")

      live
      |> form("#airplane-form",
        airplane: %{
          make: "__other__",
          make_other: "Ercoupe",
          model: "415-C",
          tail_number: "N2945H",
          initial_hobbs_reading: "100",
          year: 1946
        }
      )
      |> render_submit()

      assert {:ok, airplane} = FlightLog.Airplanes.get_airplane_by_tail_number("N2945H")
      assert {airplane.make, airplane.model} == {"Ercoupe", "415-C"}
    end

    test "asks for the model as text when the make is not listed", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      select_make(live, "__other__")

      assert has_element?(live, "#airplane-form input[type='text'][name='airplane[model]']")
      refute has_element?(live, @model_select)
      refute has_element?(live, "#airplane-form [name='airplane[model_other]']")
    end

    test "choosing other does not flag the empty text field until it is used", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      select_make(live, "Piper")

      live
      |> form("#airplane-form", airplane: %{make: "Piper", model: "__other__"})
      |> render_change()

      refute has_element?(live, "#airplane_model ~ p", "can't be blank")
      refute has_element?(live, "#airplane_model_other ~ p", "can't be blank")

      live
      |> form("#airplane-form", airplane: %{model: "__other__", model_other: ""})
      |> render_submit()

      assert has_element?(live, "#airplane_model_other ~ p", "can't be blank")
      refute has_element?(live, "#airplane_model ~ p", "can't be blank")
    end

    test "saves a model typed in when the make is listed but the model is not", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      select_make(live, "Piper")

      live
      |> form("#airplane-form", airplane: %{make: "Piper", model: "__other__"})
      |> render_change()

      live
      |> form("#airplane-form",
        airplane: %{
          make: "Piper",
          model: "__other__",
          model_other: "PA-28-236",
          tail_number: "N8236D",
          initial_hobbs_reading: "100",
          year: 1980
        }
      )
      |> render_submit()

      assert {:ok, airplane} = FlightLog.Airplanes.get_airplane_by_tail_number("N8236D")
      assert {airplane.make, airplane.model} == {"Piper", "PA-28-236"}
    end

    test "does not save a listed make with another make's model", %{conn: conn} do
      {:ok, live, _html} = live(conn, ~p"/airplanes/new")

      html =
        live
        |> element("#airplane-form")
        |> render_submit(%{
          airplane: %{
            make: "Cessna",
            model: "PA-28-161",
            tail_number: "N12345",
            initial_hobbs_reading: "100",
            year: 1980
          }
        })

      assert html =~ "can&#39;t be blank"
      assert {:error, :not_found} = FlightLog.Airplanes.get_airplane_by_tail_number("N12345")
    end

    test "editing shows an unlisted make as other", %{conn: conn, pilot: pilot} do
      airplane = airplane_fixture(%{pilot: pilot, make: "Ercoupe", model: "415-C"})

      {:ok, live, _html} = live(conn, ~p"/airplanes/#{airplane}/edit")

      assert has_element?(live, "#{@make_select} option[value='__other__'][selected]")
      assert has_element?(live, "input[name='airplane[make_other]'][value='Ercoupe']")
      assert has_element?(live, "input[name='airplane[model]'][value='415-C']")
    end

    test "editing shows an unlisted model as other", %{conn: conn, pilot: pilot} do
      airplane = airplane_fixture(%{pilot: pilot, make: "Piper", model: "Warrior"})

      {:ok, live, _html} = live(conn, ~p"/airplanes/#{airplane}/edit")

      assert has_element?(live, "#{@make_select} option[value='Piper'][selected]")
      assert has_element?(live, "#{@model_select} option[value='__other__'][selected]")
      assert has_element?(live, "input[name='airplane[model_other]'][value='Warrior']")
    end

    test "editing selects a listed make and model", %{conn: conn, pilot: pilot} do
      airplane = airplane_fixture(%{pilot: pilot, make: "Piper", model: "PA-28-181"})

      {:ok, live, _html} = live(conn, ~p"/airplanes/#{airplane}/edit")

      assert has_element?(live, "#{@make_select} option[value='Piper'][selected]")
      assert has_element?(live, "#{@model_select} option[value='PA-28-181'][selected]")
      refute has_element?(live, "[name='airplane[make_other]']")
      refute has_element?(live, "[name='airplane[model_other]']")
    end
  end
end
