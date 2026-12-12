#if !DV_RELEASE
import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Follow actual room visits and compare the same native frame with the new light disabled.
@MainActor enum WindowWarmthStudy {
    private final class Recording {
        let resident: Int, door: TownEntrance
        var frames:[CGImage]=[],amounts:[Double]=[]
        var phases=Set<String>(),tail=0,complete=false,comparison=false,changedPixels=0
        init(_ resident:Int,_ door:TownEntrance) { self.resident=resident;self.door=door }
    }
    static func write(to path:String,size:CGSize,demo:DemoOptions) {
        let folder=URL(fileURLWithPath:path,isDirectory:true)
        try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let sky=demo.sky ?? .night,scale=FramePolicy.pixelScale(for:size)
        let view=VillageView(logicalSize:FramePolicy.logicalSize(for:size),pixelScale:scale,art:demo.makeArt(),
                             reduceAmbientMotion:{ false },residentSeed:17)
        var village=demo.village ?? .demo(level:8);village.placedRelics=[]
        view.show(village:village,groundInset:4,sky:sky)
        let full=gif(folder.appendingPathComponent("village.gif"),count:96)
        var rooms:[String:Recording]=[:]
        for frame in 0..<480 {
            let people=view.residentsInTown,values=view.residentWindowWarmth
            for v in people {
                guard let visit=v.visit,let door=view.entrancesInTown.first(where:{ $0.id==visit.entranceID }) else { continue }
                let key=door.kind == .home ? "home" : "research"
                if rooms[key] == nil { rooms[key]=Recording(v.id,door) }
            }
            let recording=(240..<336).contains(frame)
            let needsImage=recording || rooms.values.contains { !$0.complete }
            if needsImage {
                let image=view.snapshot()
                if recording {
                    CGImageDestinationAddImage(full,image,delay)
                    if frame==240 || frame==335 { save(image,folder.appendingPathComponent(frame==240 ? "start.png" : "end.png")) }
                }
                for (key,room) in rooms where !room.complete {
                    guard let resident=people.first(where:{ $0.id==room.resident }) else { continue }
                    let value=values[room.door.id,default:0]
                    room.amounts.append(value)
                    if let visit=resident.visit { room.phases.insert(visit.phase.rawValue) }
                    let local=crop(image,door:room.door,scale:scale)
                    room.frames.append(local)
                    if !room.comparison && (value>=0.99 || (sky != .night && resident.visit?.phase == .inside)) {
                        let baseline=view.picture(scale:1,includeResidentWarmth:false)!.render()!
                        let off=crop(baseline,door:room.door,scale:scale)
                        save(enlarge(local),folder.appendingPathComponent("\(key)-on.png"))
                        save(enlarge(off),folder.appendingPathComponent("\(key)-off.png"))
                        let a=PixelCanvas(width:local.width,height:local.height),b=PixelCanvas(width:local.width,height:local.height)
                        a.draw(local,x:0,y:0);b.draw(off,x:0,y:0)
                        for y in 0..<local.height { for x in 0..<local.width where a.color(x,y) != b.color(x,y) { room.changedPixels += 1 } }
                        room.comparison=true
                    }
                    if resident.visit == nil && value==0 { room.tail += 1 } else { room.tail=0 }
                    if room.tail>=4 { room.complete=true }
                }
            }
            for _ in 0..<5 { view.tick(dt:0.05) }
        }
        precondition(CGImageDestinationFinalize(full))
        var details:[String:Any]=["seed":17,"sky":sky.rawValue,"observationSeconds":120,
                                  "fullFrames":96,"recordingStartsAt":60,"frameDelayMs":250]
        for (key,room) in rooms {
            let dest=gif(folder.appendingPathComponent(key+".gif"),count:room.frames.count)
            for image in room.frames { CGImageDestinationAddImage(dest,enlarge(image),delay) }
            precondition(CGImageDestinationFinalize(dest))
            if let rise=room.amounts.firstIndex(where:{ $0>0 }) {
                excerpt(room,range:max(0,rise-4)..<min(room.frames.count,rise+24),
                        path:folder.appendingPathComponent(key+"-rise.gif"))
            }
            if let fall=room.amounts.indices.dropFirst().first(where:{ room.amounts[$0]<room.amounts[$0-1] }) {
                excerpt(room,range:max(0,fall-4)..<min(room.frames.count,fall+28),
                        path:folder.appendingPathComponent(key+"-fall.gif"))
            }
            details[key]=["residentID":room.resident,"entranceID":room.door.id,"frames":room.frames.count,
                           "complete":room.complete,"phases":room.phases.sorted(),"warmth":room.amounts,
                           "peakWarmth":room.amounts.max() ?? 0,"lastWarmth":room.amounts.last ?? 0,
                           "comparisonChangedNativePixels":room.changedPixels,"comparisonSaved":room.comparison]
        }
        let data=try! JSONSerialization.data(withJSONObject:details,options:[.prettyPrinted,.sortedKeys])
        try! data.write(to:folder.appendingPathComponent("study.json"))
        print("wrote actual \(sky.rawValue) visits and same-frame lighting comparisons")
    }
    private static func excerpt(_ room:Recording,range:Range<Int>,path:URL) {
        let dest=gif(path,count:range.count)
        for i in range { CGImageDestinationAddImage(dest,enlarge(room.frames[i]),delay) }
        precondition(CGImageDestinationFinalize(dest))
    }
    private static func crop(_ image:CGImage,door:TownEntrance,scale:CGFloat)->CGImage {
        let w=Int(96*scale),h=Int(64*scale),x=max(0,min(Int((door.x-48)*Double(scale)),image.width-w))
        let source=image.cropping(to:CGRect(x:x,y:image.height-h,width:w,height:h))!
        let copy=PixelCanvas(width:w,height:h);copy.draw(source,x:0,y:0);return copy.image()
    }
    private static func enlarge(_ image:CGImage)->CGImage {
        let ctx=CGContext(data:nil,width:576,height:384,bitsPerComponent:8,bytesPerRow:0,
                          space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipFirst.rawValue)!
        ctx.interpolationQuality = .none;ctx.setShouldAntialias(false)
        ctx.draw(image,in:CGRect(x:0,y:0,width:576,height:384));return ctx.makeImage()!
    }
    private static var delay:CFDictionary { [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.25]] as CFDictionary }
    private static func gif(_ path:URL,count:Int)->CGImageDestination {
        let result=CGImageDestinationCreateWithURL(path as CFURL,UTType.gif.identifier as CFString,count,nil)!
        CGImageDestinationSetProperties(result,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary);return result
    }
    private static func save(_ image:CGImage,_ path:URL) {
        let dest=CGImageDestinationCreateWithURL(path as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(dest,image,nil);precondition(CGImageDestinationFinalize(dest))
    }
}
#endif
