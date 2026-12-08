defmodule FlightLog.Airplanes.FaaRegistryTest do
  use ExUnit.Case, async: true

  alias FlightLog.Airplanes.FaaRegistry

  describe "normalize_make/1" do
    test "strips corporate suffixes and title-cases the name" do
      assert FaaRegistry.normalize_make("DIAMOND AIRCRAFT IND INC") == "Diamond"
      assert FaaRegistry.normalize_make("MOONEY AIRCRAFT CORP.") == "Mooney"
      assert FaaRegistry.normalize_make("AERO COMMANDER") == "Aero Commander"
    end

    test "strips spaced-out legal entity abbreviations and expands ACFT" do
      assert FaaRegistry.normalize_make("EMBRAER S A") == "Embraer"
      assert FaaRegistry.normalize_make("PARTENAVIA S P A") == "Partenavia"
      assert FaaRegistry.normalize_make("REIMS AVIATION S.A.") == "Reims"
      assert FaaRegistry.normalize_make("FOUND ACFT CANADA") == "Found Aircraft Canada"
      assert FaaRegistry.normalize_make("GULFSTREAM-SCHWEIZER A/C CORP") == "Gulfstream Schweizer"
    end

    test "merges hyphenated and spaced spellings of a name" do
      assert FaaRegistry.normalize_make("BRITTEN-NORMAN") ==
               FaaRegistry.normalize_make("BRITTEN NORMAN")

      assert FaaRegistry.normalize_make("NORTH AMERICAN-MEDORE") ==
               FaaRegistry.normalize_make("NORTH AMERICAN MEDORE")

      assert FaaRegistry.normalize_make("EXTRA-FLUGZEUGBAU") == "Extra"
    end

    test "uses conventional capitalization for names and acronyms" do
      assert FaaRegistry.normalize_make("DEHAVILLAND") == "de Havilland"
      assert FaaRegistry.normalize_make("MCCLISH") == "McClish"
      assert FaaRegistry.normalize_make("C.A.S.A.") == "CASA"
      assert FaaRegistry.normalize_make("WSK PZL MIELEC") == "WSK PZL Mielec"
      assert FaaRegistry.normalize_make("BRITTEN NORMAN") == "Britten-Norman"
    end

    test "merges known manufacturer aliases into one make" do
      assert FaaRegistry.normalize_make("NEW PIPER AIRCRAFT INC") == "Piper"
      assert FaaRegistry.normalize_make("BEECH") == "Beechcraft"
      assert FaaRegistry.normalize_make("HAWKER BEECHCRAFT CORP") == "Beechcraft"
      assert FaaRegistry.normalize_make("GATES LEAR JET CORP.") == "Learjet"
      assert FaaRegistry.normalize_make("S.O.C.A.T.A.") == "SOCATA"
      assert FaaRegistry.normalize_make("DEHAVILLAND ACFT OF CANADA") == "de Havilland Canada"
    end
  end

  @reference_header "﻿CODE,MFR,MODEL,TYPE-ACFT,TYPE-ENG,AC-CAT,BUILD-CERT-IND,NO-ENG,NO-SEATS,AC-WEIGHT,SPEED,TC-DATA-SHEET,TC-DATA-HOLDER,\n"
  @master_header "﻿N-NUMBER,SERIAL NUMBER,MFR MDL CODE,ENG MFR MDL,YEAR MFR,\n"

  defp reference_line(code, mfr, model, type_acft, cert, weight) do
    "#{code},#{String.pad_trailing(mfr, 30)},#{String.pad_trailing(model, 20)},#{type_acft},1 ,1,#{cert},01,004,#{weight},0108,               ,                                                  ,\n"
  end

  defp master_lines(code, count \\ 5) do
    List.duplicate("47881,28-7816001                    ,#{code},17003,1978,\n", count)
  end

  describe "build_catalog/2" do
    test "returns normalized make and model for a registered certificated light airplane" do
      reference = [
        @reference_header,
        reference_line("7102803", "PIPER AIRCRAFT INC", "PA-28-161", "4", "0", "CLASS 1")
      ]

      master = [@master_header | master_lines("7102803")]

      assert FaaRegistry.build_catalog(reference, master) == [
               %{make: "Piper", model: "PA-28-161"}
             ]
    end

    test "excludes non-airplanes, uncertificated, heavy and unregistered models" do
      reference = [
        @reference_header,
        reference_line("0001", "ROBINSON HELICOPTER", "R44", "6", "0", "CLASS 1"),
        reference_line("0002", "VANS", "RV-7", "4", "1", "CLASS 1"),
        reference_line("0003", "BOEING", "737-800", "5", "0", "CLASS 3"),
        reference_line("0004", "CESSNA", "172S", "4", "0", "CLASS 1"),
        reference_line("0005", "BEECH", "58", "5", "0", "CLASS 2")
      ]

      master = [@master_header | Enum.flat_map(~w(0001 0002 0003 0005), &master_lines/1)]

      assert FaaRegistry.build_catalog(reference, master) == [
               %{make: "Beechcraft", model: "58"}
             ]
    end

    test "returns each make and model once, sorted by make then model" do
      reference = [
        @reference_header,
        reference_line("0001", "RAYTHEON AIRCRAFT COMPANY", "58", "5", "0", "CLASS 2"),
        reference_line("0002", "CESSNA", "182T", "4", "0", "CLASS 1"),
        reference_line("0003", "BEECH", "58", "5", "0", "CLASS 2"),
        reference_line("0004", "CESSNA", "172S", "4", "0", "CLASS 1")
      ]

      master = [@master_header | Enum.flat_map(~w(0001 0002 0003 0004), &master_lines/1)]

      assert FaaRegistry.build_catalog(reference, master) == [
               %{make: "Beechcraft", model: "58"},
               %{make: "Cessna", model: "172S"},
               %{make: "Cessna", model: "182T"}
             ]
    end

    test "raises when a row's field count does not match the header" do
      reference = [
        @reference_header,
        reference_line("0001", "CESSNA", "172S, SKYHAWK", "4", "0", "CLASS 1")
      ]

      assert_raise ArgumentError, ~r/expected 14 fields, got 15/, fn ->
        FaaRegistry.build_catalog(reference, [@master_header | master_lines("0001")])
      end
    end

    test "excludes makes with fewer than five registered aircraft, such as individual rebuilders" do
      reference = [
        @reference_header,
        reference_line("0001", "BEECH/CLARK K E", "35", "4", "0", "CLASS 1"),
        reference_line("0002", "MOONEY", "M20J", "4", "0", "CLASS 1"),
        reference_line("0003", "MOONEY AIRCRAFT CORP.", "M20K", "4", "0", "CLASS 1")
      ]

      master =
        [@master_header] ++
          master_lines("0001", 4) ++ master_lines("0002", 2) ++ master_lines("0003", 3)

      assert FaaRegistry.build_catalog(reference, master) == [
               %{make: "Mooney", model: "M20J"},
               %{make: "Mooney", model: "M20K"}
             ]
    end
  end
end
