import CoreGraphics
import DiagramCore

/// ダイヤグラムに表示する向きの列車と、拡大率を掛けた座標
struct DiagramTrainPlacement {
    let coordinates: DiagramCoordinates
    let trainPaths: [DiagramGeometry.TrainPath]
    /// 0 時をまたぐ丸印・列車名・時刻の点を、隣の日の周にも置くための横のずらし幅。
    ///
    /// 線は `DiagramGeometry` が分単位で隣の日の分を作るが、丸印と列車名は大きさが点単位で、拡大率によって 0 時をまたぐかが変わるため、描くときにずらす。
    let dayShifts: [CGFloat]

    init(
        geometry: DiagramGeometry,
        coordinates: DiagramCoordinates,
        directions: Set<TrainDirection>
    ) {
        self.coordinates = coordinates
        self.trainPaths = geometry.trainPaths.filter { directions.contains($0.direction) }
        self.dayShifts = [-coordinates.dayWidth, 0, coordinates.dayWidth]
    }

    func trainPaths(of trainIDs: Set<Train.ID>) -> [DiagramGeometry.TrainPath] {
        trainPaths.filter { trainIDs.contains($0.id) }
    }

    /// `margin` は折れ線の範囲を広げる幅で、線の太さの分を含めるのに使う。
    func visibleTrains(
        in rect: CGRect,
        margin: CGFloat
    ) -> [(DiagramGeometry.TrainPath, [DiagramGeometry.Polyline])] {
        trainPaths.compactMap { trainPath in
            let polylines = trainPath.polylines.filter { polyline in
                coordinates.rect(fromGeometry: polyline.bounds)
                    .insetBy(dx: -margin, dy: -margin)
                    .intersects(rect)
            }
            guard !polylines.isEmpty else { return nil }

            return (trainPath, polylines)
        }
    }
}
