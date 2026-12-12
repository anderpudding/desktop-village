#if !DV_RELEASE
import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Crops the actual VillageView recording; neither visits nor poses are staged.
@MainActor enum VisitStudy {
    private final class Recording {
        let resident: Int, door: TownEntrance
        var frames: [CGImage] = []
        var phases = Set<String>()
        var tail = 0, complete = false
        init(_ resident: Int,_ door: TownEntrance) { self.resident=resident;self.door=door }
    }

    static func write(to path: String, size: CGSize, demo: DemoOptions) {
        let folder=URL(fileURLWithPath:path,isDirectory:true)
        try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let scale=FramePolicy.pixelScale(for:size),sky=demo.sky ?? .day
        let view=VillageView(logicalSize:FramePolicy.logicalSize(for:size),pixelScale:scale,art:demo.makeArt(),
                             reduceAmbientMotion:{ false },residentSeed:17)
        var village=demo.village ?? .demo(level:8);village.placedRelics=[]
        view.show(village:village,groundInset:4,sky:sky)
        let count=224
        let destination=gif(folder.appendingPathComponent("village.gif"),count:count)
        var recordings: [String:Recording] = [:]
        for frame in 0..<count {
            let image=view.snapshot(),people=view.residentsInTown
            CGImageDestinationAddImage(destination,image,delay(0.25))
            if frame==0 || frame==count-1 { save(image,folder.appendingPathComponent(frame==0 ? "start.png" : "end.png")) }
            for person in people {
                guard let visit=person.visit,
                      let door=view.entrancesInTown.first(where:{ $0.id==visit.entranceID }) else { continue }
                let key=door.kind == .home ? "home" : "research"
                if recordings[key] == nil { recordings[key]=Recording(person.id,door) }
            }
            for (key,record) in recordings where !record.complete {
                guard let person=people.first(where:{ $0.id==record.resident }) else { continue }
                if let visit=person.visit { record.phases.insert(visit.phase.rawValue) }
                else { record.tail += 1 }
                let x=max(0,min(Int((record.door.x-48)*Double(scale)),image.width-Int(96*scale)))
                let crop=image.cropping(to:CGRect(x:x,y:image.height-Int(64*scale),width:Int(96*scale),height:Int(64*scale)))!
                let copy=PixelCanvas(width:crop.width,height:crop.height);copy.draw(crop,x:0,y:0)
                let local=copy.image();record.frames.append(local)
                if let visit=person.visit, visit.phase == .entering && visit.elapsed>=0.65 && visit.elapsed<0.95 {
                    save(enlarge(local),folder.appendingPathComponent("\(key)-threshold.png"))
                }
                if let visit=person.visit, visit.phase == .inside && record.phases.insert("savedInside").inserted {
                    save(enlarge(local),folder.appendingPathComponent("\(key)-inside.png"))
                }
                if let visit=person.visit, visit.phase == .exiting && visit.elapsed>=0.5 {
                    save(enlarge(local),folder.appendingPathComponent("\(key)-exit.png"))
                }
                if record.tail>=4 { record.complete=true }
            }
            for _ in 0..<5 { view.tick(dt:0.05) }
        }
        precondition(CGImageDestinationFinalize(destination))
        var details: [String:Any] = ["seed":17,"frames":count,"seconds":56,"sky":sky.rawValue]
        for (key,record) in recordings {
            let output=gif(folder.appendingPathComponent("\(key).gif"),count:record.frames.count)
            for image in record.frames { CGImageDestinationAddImage(output,enlarge(image),delay(0.25)) }
            precondition(CGImageDestinationFinalize(output))
            details[key] = ["residentID":record.resident,"entranceID":record.door.id,"doorX":record.door.x,
                            "phases":record.phases.filter { $0 != "savedInside" }.sorted(),
                            "complete":record.complete,"frames":record.frames.count]
        }
        let data=try! JSONSerialization.data(withJSONObject:details,options:[.prettyPrinted,.sortedKeys])
        try! data.write(to:folder.appendingPathComponent("study.json"))
        print(String(data:data,encoding:.utf8)!)
    }

    private static func enlarge(_ image: CGImage) -> CGImage {
        let ctx=CGContext(data:nil,width:576,height:384,bitsPerComponent:8,bytesPerRow:0,
                          space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipFirst.rawValue)!
        ctx.interpolationQuality = .none;ctx.setShouldAntialias(false)
        ctx.draw(image,in:CGRect(x:0,y:0,width:576,height:384));return ctx.makeImage()!
    }
    private static func gif(_ path: URL, count: Int) -> CGImageDestination {
        let result=CGImageDestinationCreateWithURL(path as CFURL,UTType.gif.identifier as CFString,count,nil)!
        CGImageDestinationSetProperties(result,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        return result
    }
    private static func delay(_ seconds: Double) -> CFDictionary {
        [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:seconds]] as CFDictionary
    }
    private static func save(_ image: CGImage,_ path: URL) {
        let dest=CGImageDestinationCreateWithURL(path as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(dest,image,nil);precondition(CGImageDestinationFinalize(dest))
    }
}
#endif
