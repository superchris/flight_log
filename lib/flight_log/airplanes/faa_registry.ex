defmodule FlightLog.Airplanes.FaaRegistry do
  @moduledoc """
  Builds the aircraft catalog from the FAA Releasable Aircraft Database
  (https://registry.faa.gov/database/ReleasableAircraft.zip).
  """

  # Filters out one-off rebuilders the FAA lists as manufacturers, such as
  # "BEECH/CLARK K E".
  @min_registrations_per_make 5

  @corporate_suffixes ~w(
    INC INCORPORATED CORP CORPORATION CO COMPANY LLC LTD LIMITED GMBH SA SAS SPA AG
    AIRCRAFT AIRPLANE AIRPLANES AVIATION AVN INDUSTRIES IND MFG DIV DIVISION
  )

  # The FAA lists some manufacturers under several names (successor
  # companies, abbreviations). Keys are names after suffix stripping; values
  # are display names.
  @make_aliases %{
    "BEECH" => "Beechcraft",
    "HAWKER BEECHCRAFT" => "Beechcraft",
    "RAYTHEON" => "Beechcraft",
    "BRITTEN NORMAN" => "Britten-Norman",
    "PILATUS BRITTEN NORMAN" => "Pilatus Britten-Norman",
    "CIRRUS DESIGN" => "Cirrus",
    "COMPAGNIE DAHER" => "Daher",
    "DASSAULT BREGUET" => "Dassault",
    "DEHAVILLAND AIRCRAFT OF CANADA" => "de Havilland Canada",
    "DEHAVILLAND CANADA" => "de Havilland Canada",
    "ECLIPSE AEROSPACE" => "Eclipse",
    "EMBRAER EXECUTIVE" => "Embraer",
    "EMBRAER EMPRESA BRASILEIRA DE" => "Embraer",
    "EXTRA FLUGZEUGBAU" => "Extra",
    "EXTRA FLUGZEUGPRODUKTIONS" => "Extra",
    "EXTRA FLUGZEUGPRODUKTIONS UND" => "Extra",
    "GAME AEROSPACE" => "Game Composites",
    "GATES LEAR JET" => "Learjet",
    "GATES LEARJET" => "Learjet",
    "GULFSTREAM AM CORP COMM" => "Gulfstream American",
    "MOONEY INTERNATIONAL" => "Mooney",
    "NEW PIPER" => "Piper",
    "PIAGGIO AERO" => "Piaggio",
    "PILATUS FLUGZEUGWERKE" => "Pilatus",
    "PITTS AEROBATICS" => "Pitts",
    "RYAN AERONAUTICAL" => "Ryan",
    "SHORT BROS" => "Short Brothers",
    "SHORT BROS & HARLAND" => "Short Brothers",
    "SIAI MARCHETTI" => "SIAI-Marchetti"
  }

  @acronyms ~w(CASA EADS OMF PZL SIAI SOCATA WSK)
  @word_casing %{"DEHAVILLAND" => "de Havilland", "MCCLISH" => "McClish"}

  @doc """
  Builds catalog entries from the lines of the registry's `ACFTREF.txt`
  (aircraft reference) and `MASTER.txt` (registered aircraft) files.
  """
  def build_catalog(reference_lines, master_lines) do
    registrations =
      master_lines
      |> parse_rows()
      |> Enum.frequencies_by(& &1["MFR MDL CODE"])

    registered_models =
      reference_lines
      |> parse_rows()
      |> Enum.filter(
        &(light_certificated_airplane?(&1) and Map.has_key?(registrations, &1["CODE"]))
      )
      |> Enum.map(fn row ->
        {%{make: normalize_make(row["MFR"]), model: row["MODEL"]}, registrations[row["CODE"]]}
      end)

    registrations_by_make =
      Enum.reduce(registered_models, %{}, fn {%{make: make}, count}, totals ->
        Map.update(totals, make, count, &(&1 + count))
      end)

    registered_models
    |> Enum.filter(fn {%{make: make}, _count} ->
      registrations_by_make[make] >= @min_registrations_per_make
    end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.uniq()
    |> Enum.sort_by(&{&1.make, &1.model})
  end

  # TYPE-ACFT 4/5: fixed wing single/multi engine. BUILD-CERT-IND 0: type
  # certificated. AC-WEIGHT CLASS 1/2: up to 12,499 lbs.
  defp light_certificated_airplane?(row) do
    row["TYPE-ACFT"] in ["4", "5"] and row["BUILD-CERT-IND"] == "0" and
      row["AC-WEIGHT"] in ["CLASS 1", "CLASS 2"]
  end

  defp parse_rows(lines) do
    lines
    |> Stream.map(&split_line/1)
    |> Stream.transform(nil, fn
      header, nil ->
        {[], header}

      fields, header when length(fields) == length(header) ->
        {[header |> Enum.zip(fields) |> Map.new()], header}

      fields, header ->
        raise ArgumentError,
              "expected #{length(header)} fields, got #{length(fields)}: #{Enum.join(fields, ",")}"
    end)
  end

  defp split_line(line) do
    line
    |> String.trim_leading("﻿")
    |> String.trim_trailing()
    |> String.split(",")
    |> Enum.map(&String.trim/1)
  end

  @doc """
  Turns an FAA manufacturer name into a display name, e.g.
  `"DIAMOND AIRCRAFT IND INC"` becomes `"Diamond"`.
  """
  def normalize_make(name) do
    name
    |> String.replace("A/C", "AIRCRAFT")
    |> String.replace([".", ",", "-"], " ")
    |> String.split()
    |> join_spelled_out_letters()
    |> Enum.map(&if(&1 == "ACFT", do: "AIRCRAFT", else: &1))
    |> strip_suffixes()
    |> Enum.join(" ")
    |> then(fn name -> Map.get_lazy(@make_aliases, name, fn -> title_case(name) end) end)
  end

  # ["EMBRAER", "S", "A"] -> ["EMBRAER", "SA"]
  defp join_spelled_out_letters(words) do
    words
    |> Enum.chunk_by(&(String.length(&1) == 1))
    |> Enum.flat_map(fn
      [letter, _ | _] = letters when byte_size(letter) == 1 -> [Enum.join(letters)]
      words -> words
    end)
  end

  defp strip_suffixes(words) do
    case Enum.split(words, -1) do
      {[_ | _] = rest, [last]} ->
        if last in @corporate_suffixes, do: strip_suffixes(rest), else: words

      _ ->
        words
    end
  end

  defp title_case(name) do
    Regex.replace(~r/[A-Z']+/, name, fn
      word when word in @acronyms -> word
      word -> Map.get_lazy(@word_casing, word, fn -> String.capitalize(word) end)
    end)
  end
end
