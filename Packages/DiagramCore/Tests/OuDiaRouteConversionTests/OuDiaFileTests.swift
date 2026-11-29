import DiagramCore
import Foundation
import OuDiaRouteConversion
import Testing

struct OuDiaFileTests {
    @Test(
        "編集せずに書き出した場合、元のファイルとバイト単位で一致する",
        arguments: [
            "quirks",
            "version101",
        ]
    )
    func roundTripFixture(name: String) throws {
        let data = try Self.fixtureData(named: name)
        let (route, file) = try OuDiaFile.read(data)
        let result = try file.data(writing: route)

        #expect(result == data)
    }

    @Test(
        "既定の駅間幅を変えずに書き出した場合、60 の倍数でない値や範囲外の値もファイルの値のまま残る",
        arguments: [
            "90",
            "3600",
        ]
    )
    func keepUneditedDefaultStationSpacing(ouDiaValue: String) throws {
        let text = try Self.text(of: Self.fixtureData(named: "version101")).replacingOccurrences(
            of: "DiagramDgrYZahyouKyoriDefault=60\r\n",
            with: "DiagramDgrYZahyouKyoriDefault=\(ouDiaValue)\r\n"
        )
        let data = try #require(text.data(using: .shiftJIS))
        let (route, file) = try OuDiaFile.read(data)

        let result = try file.data(writing: route)

        #expect(result == data)
    }

    @Test("OuDia の『列車を挿入』で足した空の列車を含むファイルを編集せずに書き出した場合、元のファイルとバイト単位で一致する")
    func roundTripBlankTrain() throws {
        let text = try Self.text(of: Self.fixtureData(named: "version101"))
        let blankTrainText = text.replacingOccurrences(
            of: "Kudari.\r\nRessya.\r\n",
            with: "Kudari.\r\nRessya.\r\n.\r\nRessya.\r\n"
        )
        try #require(blankTrainText != text)
        let data = try #require(blankTrainText.data(using: .shiftJIS))
        let (route, file) = try OuDiaFile.read(data)

        let result = try file.data(writing: route)

        #expect(result == data)
    }

    @Test("ファイルの既定の駅間幅が 300 の場合、読み込んだ値が 5 分になり、7 分に変えて書き出す値が 420 になる")
    func writeEditedDefaultStationSpacing() throws {
        let sourceText = try Self.text(of: Self.fixtureData(named: "version101"))
            .replacingOccurrences(
                of: "DiagramDgrYZahyouKyoriDefault=60\r\n",
                with: "DiagramDgrYZahyouKyoriDefault=300\r\n"
            )
        let sourceData = try #require(sourceText.data(using: .shiftJIS))
        var (route, file) = try OuDiaFile.read(sourceData)
        let loadedSpacing = route.defaultStationSpacing
        route.defaultStationSpacing = .init(minutes: 7)

        let text = try Self.text(of: file.data(writing: route))

        let expectedLoadedSpacing = DefaultStationSpacing(minutes: 5)
        #expect(loadedSpacing == expectedLoadedSpacing)
        #expect(text.contains("DiagramDgrYZahyouKyoriDefault=420\r\n"))
    }

    @Test("上り列車の駅時刻を、駅の一覧を逆にたどった駅に割り当てる")
    func upTrainStationTimes() throws {
        let (route, _) = try OuDiaFile.read(Self.fixtureData(named: "quirks"))
        let upTrain = try #require(route.timetables.first?.upTrains.first)
        let firstStation = try #require(route.stations.first)
        let lastStation = try #require(route.stations.last)

        let lastStationTime = upTrain.stationTimes[lastStation.id]
        let firstStationTime = upTrain.stationTimes[firstStation.id]

        let expectedLastStationTime = StationTime(
            handling: .stop,
            departure: TrainTime(hour: 8, minute: 0)
        )
        let expectedFirstStationTime = StationTime(
            handling: .stop,
            arrival: TrainTime(hour: 8, minute: 15)
        )
        #expect(lastStationTime == expectedLastStationTime)
        #expect(firstStationTime == expectedFirstStationTime)
    }

    @Test("1 駅の時刻を変えた場合、その駅の文字列だけを書き換え、運行なしの 0 や末尾のカンマなどほかの文字列は残す")
    func writeEditedStationTime() throws {
        var (route, file) = try OuDiaFile.read(Self.fixtureData(named: "quirks"))
        let middleStationID = route.stations[1].id
        var train = route.timetables[0].downTrains[1]
        var middleStationTime = try #require(train.stationTimes[middleStationID])
        middleStationTime.arrival = TrainTime(hour: 7, minute: 6)
        train.setStationTime(middleStationTime, at: middleStationID)
        route.timetables[0].downTrains[1] = train

        let text = try Self.text(of: file.data(writing: route))

        #expect(text.contains("EkiJikoku=0,1;706/,\r\n"))
    }

    @Test("列車種別を並べ替えた場合、列車の種別番号を並べ替えた後の番号で書く")
    func writeReorderedTrainTypes() throws {
        var (route, file) = try OuDiaFile.read(Self.fixtureData(named: "quirks"))
        route.trainTypes.reverse()

        let (rereadRoute, _) = try OuDiaFile.read(file.data(writing: route))
        let trainTypeNames = rereadRoute.timetables[0].downTrains.compactMap { train in
            rereadRoute.trainType(with: train.trainTypeID)?.name
        }

        #expect(trainTypeNames == ["快速", "普通"])
    }

    @Test("新規作成したファイルに駅と列車を足して書き出した場合、読み込み直すと駅名と各駅の時刻が同じになる")
    func writeNewFile() throws {
        var (route, file) = OuDiaFile.makeNew()
        let stations = [Station(name: "甲"), Station(name: "乙")]
        route.stations = stations
        route.timetables[0].downTrains = [
            Train(
                direction: .down,
                trainTypeID: route.trainTypes[0].id,
                number: "1",
                stationTimes: [
                    stations[0].id: .init(
                        handling: .stop,
                        departure: TrainTime(hour: 6, minute: 0)
                    ),
                    stations[1].id: .init(handling: .stop, arrival: TrainTime(hour: 6, minute: 10)),
                ]
            )
        ]

        let text = try Self.text(of: file.data(writing: route))
        let (rereadRoute, _) = try OuDiaFile.read(file.data(writing: route))

        #expect(text.contains("Rosenmei=\r\nEki.\r\nEkimei=甲\r\n"))
        let rereadStationIDs = rereadRoute.stations.map(\.id)
        let rereadTrain = try #require(rereadRoute.timetables[0].downTrains.first)
        let firstStationTime = rereadTrain.stationTimes[rereadStationIDs[0]]
        let secondStationTime = rereadTrain.stationTimes[rereadStationIDs[1]]
        #expect(rereadRoute.stations.map(\.name) == ["甲", "乙"])
        #expect(
            firstStationTime == .init(handling: .stop, departure: TrainTime(hour: 6, minute: 0))
        )
        #expect(
            secondStationTime == .init(handling: .stop, arrival: TrainTime(hour: 6, minute: 10))
        )
    }

    /// 手元の実在するファイルで確かめる。ファイルは公開できないため、リポジトリに含めず、環境変数でフォルダを渡したときだけ実行する。
    @Test(
        "手元の実在するファイルを編集せずに書き出した場合、元のファイルとバイト単位で一致する",
        .enabled(if: ProcessInfo.processInfo.environment["OUDIA_SAMPLE_DIRECTORY"] != nil)
    )
    func roundTripLocalFiles() throws {
        let directoryPath = try #require(
            ProcessInfo.processInfo.environment["OUDIA_SAMPLE_DIRECTORY"]
        )
        let enumerator = FileManager.default.enumerator(atPath: directoryPath)
        let paths = (enumerator?.allObjects as? [String] ?? []).filter { $0.hasSuffix(".oud") }
        try #require(!paths.isEmpty)

        for path in paths {
            let data = try Data(contentsOf: URL(filePath: directoryPath).appending(path: path))
            let (route, file) = try OuDiaFile.read(data)
            let result = try file.data(writing: route)

            #expect(result == data, "\(path)")
        }
    }

    private static func fixtureData(named name: String) throws -> Data {
        let url = try #require(
            Bundle.module.url(
                forResource: name,
                withExtension: "oud",
                subdirectory: "Fixtures"
            )
        )
        return try Data(contentsOf: url)
    }

    private static func text(of data: Data) throws -> String {
        try #require(String(data: data, encoding: .shiftJIS))
    }
}
