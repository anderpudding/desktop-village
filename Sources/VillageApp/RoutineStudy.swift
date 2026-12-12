#if !DV_RELEASE
import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Observe actual residents for two minutes; record the settled scene at t=60...84.
@MainActor enum RoutineStudy {
    static func write(to path:String,size:CGSize,demo:DemoOptions) {
        let folder=URL(fileURLWithPath:path,isDirectory:true)
        try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let sky=demo.sky ?? .day
        let view=VillageView(logicalSize:FramePolicy.logicalSize(for:size),pixelScale:FramePolicy.pixelScale(for:size),
                             art:demo.makeArt(),reduceAmbientMotion:{ false },residentSeed:17)
        var village=demo.village ?? .demo(level:8);village.placedRelics=[]
        view.show(village:village,groundInset:4,sky:sky)
        let full=gif(folder.appendingPathComponent("village.gif")),street=gif(folder.appendingPathComponent("street.gif"))
        var previous=Set<Int>(),homes=0,labs=0,homeTime=0.0,labTime=0.0
        var minimumOutside=Int.max,minimumVisible=Int.max,totalVisible=0,population=0
        var rendered=0
        for frame in 0..<480 {
            let people=view.residentsInTown,visitors=people.filter { $0.visit != nil }
            population=people.count
            minimumOutside=min(minimumOutside,population-visitors.count)
            let visible=people.filter { $0.visit?.isVisible != false }.count
            minimumVisible=min(minimumVisible,visible);totalVisible += visible
            for person in visitors {
                let trip=person.visit!,door=view.entrancesInTown.first { $0.id==trip.entranceID }!
                let home=door.kind == .home
                if !previous.contains(person.id) { if home { homes += 1 } else { labs += 1 } }
                if trip.phase == .inside { if home { homeTime += 0.25 } else { labTime += 0.25 } }
            }
            previous=Set(visitors.map(\.id))
            if (240..<336).contains(frame) {
                let image=view.snapshot()
                CGImageDestinationAddImage(full,image,delay)
                let strip=image.cropping(to:CGRect(x:0,y:image.height-200,width:image.width,height:200))!
                CGImageDestinationAddImage(street,strip,delay)
                if rendered==0 || rendered==95 {
                    save(image,folder.appendingPathComponent(rendered==0 ? "start.png" : "end.png"))
                    save(strip,folder.appendingPathComponent(rendered==0 ? "street-start.png" : "street-end.png"))
                }
                rendered += 1
            }
            for _ in 0..<5 { view.tick(dt:0.05) }
        }
        precondition(CGImageDestinationFinalize(full) && CGImageDestinationFinalize(street))
        let details:[String:Any] = ["seed":17,"sky":sky.rawValue,"observationSeconds":120,"population":population,
                                    "homeVisits":homes,"researchVisits":labs,"homeResidentSeconds":homeTime,
                                    "researchResidentSeconds":labTime,"meanResidentsAtHome":homeTime/120,
                                    "meanResidentsInResearch":labTime/120,"minimumOutside":minimumOutside,
                                    "minimumVisible":minimumVisible,"meanVisible":Double(totalVisible)/480,
                                    "recordingStartsAt":60,"recordingSeconds":24,"recordedFrames":rendered,"frameDelayMs":250]
        let data=try! JSONSerialization.data(withJSONObject:details,options:[.prettyPrinted,.sortedKeys])
        try! data.write(to:folder.appendingPathComponent("study.json"));print(String(data:data,encoding:.utf8)!)
    }
    private static var delay:CFDictionary { [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.25]] as CFDictionary }
    private static func gif(_ path:URL)->CGImageDestination {
        let result=CGImageDestinationCreateWithURL(path as CFURL,UTType.gif.identifier as CFString,96,nil)!
        CGImageDestinationSetProperties(result,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        return result
    }
    private static func save(_ image:CGImage,_ path:URL) {
        let dest=CGImageDestinationCreateWithURL(path as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(dest,image,nil);precondition(CGImageDestinationFinalize(dest))
    }
}
#endif
