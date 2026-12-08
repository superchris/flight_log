defmodule Mix.Tasks.FlightLog.Gen.AircraftCatalogTest do
  use ExUnit.Case, async: true

  alias FlightLog.Airplanes.AircraftCatalog

  @moduletag :tmp_dir

  test "writes the catalog built from the FAA reference and master files", %{tmp_dir: tmp_dir} do
    reference = Path.join(tmp_dir, "ACFTREF.txt")
    master = Path.join(tmp_dir, "MASTER.txt")
    output = Path.join(tmp_dir, "aircraft_catalog.tsv")

    File.write!(reference, """
    ﻿CODE,MFR,MODEL,TYPE-ACFT,TYPE-ENG,AC-CAT,BUILD-CERT-IND,NO-ENG,NO-SEATS,AC-WEIGHT,SPEED,TC-DATA-SHEET,TC-DATA-HOLDER,
    7102803,PIPER                         ,PA-28-161           ,4,1 ,1,0,01,004,CLASS 1,0108,               ,                                                  ,
    """)

    File.write!(master, [
      "﻿N-NUMBER,SERIAL NUMBER,MFR MDL CODE,ENG MFR MDL,YEAR MFR,\n"
      | List.duplicate("47881,28-7816001                    ,7102803,17003,1978,\n", 5)
    ])

    Mix.Tasks.FlightLog.Gen.AircraftCatalog.run([reference, master, output])

    assert AircraftCatalog.read!(output) == [%{make: "Piper", model: "PA-28-161"}]
  end
end
