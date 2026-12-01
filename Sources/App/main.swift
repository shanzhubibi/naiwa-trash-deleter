import AppKit
import FinderSync
import QuartzCore
import ImageIO

let app = NSApplication.shared
let assets = Bundle.main.resourceURL!.appendingPathComponent("frames")
private enum SoundEffects {
    private static let key = "soundEffectsEnabled"

    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

let counts = ["walk":40,"look":36,"laugh":88,"point":79,"eat":97,"squat":98,"leaveStart":12,"depart":40,"poop":1]
func image(_ path:String)->NSImage? {
    guard let source=CGImageSourceCreateWithURL(assets.appendingPathComponent(path) as CFURL,nil),
          let decoded=CGImageSourceCreateThumbnailAtIndex(source,0,[
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceThumbnailMaxPixelSize:576,
            kCGImageSourceShouldCacheImmediately:true
          ] as CFDictionary) else{return nil}
    return NSImage(cgImage:decoded,size:.zero)
}
func clamp(_ x:CGFloat,_ a:CGFloat,_ b:CGFloat)->CGFloat { min(max(x,a),max(a,b)) }
func blend(_ a:NSPoint,_ b:NSPoint,_ t:CGFloat)->NSPoint { .init(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t) }
final class SceneView:NSView {
    weak var scene:Scene?
    override func draw(_ dirtyRect:NSRect){scene?.draw()}
}
final class Bubble:NSPanel {
    override var canBecomeKey:Bool {true}
}
final class Scene:NSObject {
    private var screen:NSRect
    private var visible:NSRect
    private var window:NSPanel
    private var view:SceneView
    private var bubble:Bubble?
    private var link:CADisplayLink?
    private var started:CFTimeInterval=0
    private var phase="walk"
    private let trashTargets: [TrashTarget]
    private let icon:NSImage
    private let iconSide: CGFloat
    private let target:NSPoint
    private let placement: ScenePlacement
    private let approachStop:NSPoint
    private let stop:NSPoint
    private let start:NSPoint
    private let end:NSPoint
    private let scale:CGFloat
    private let trash:NSPoint
    private let proxy:Bool
    private let demo:Bool
    private var position=NSPoint.zero
    private var frog:NSImage?
    private var cache:[String:[NSImage]]=[:]
    private var alpha:CGFloat=1
    private var facing:CGFloat=1
    private var t:CGFloat=0
    private var demoConfirmed=false
    private var prop:NSImage?
    private var didLandProp=false
    private let iconLiftTime: CGFloat = 0.24
    private let swallowTime:CGFloat=1.36666667
    private let burpTime:CGFloat=2.30000000
    // The first departing step is planted by this frame.
    private let binFlightStart: CGFloat = 26.0 / 30.0
    private let binArrival: CGFloat = 2.52
    private let dropFrame=41
    private let landingFrame=50
    private var sounds:[String:NSSound]=[:]
    private var phaseCues=Set<String>()
    private let feet:[CGFloat]=[0.16,0.88,1.60,2.32]

    var done:(()->Void)?
    init?(targets: [TrashTarget], demo: Bool, click: FinderClick?) {
        let file = targets.first?.url
        let screens = NSScreen.screens
        guard let display = screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return nil }
        let hit = click?.point
        let clickedScreen = screens.first { screen in hit.map(screen.frame.contains) ?? false }
        let anchor = clickedScreen == nil ? nil : hit
        let active = clickedScreen ?? display
        let frame=active.frame
        let bounds=active.visibleFrame.offsetBy(dx:-frame.minX,dy:-frame.minY)
        screen=frame;visible=bounds;self.demo=demo;trashTargets=targets
        if targets.count > 1, let groupIcon = NSImage(systemSymbolName: "square.on.square", accessibilityDescription: nil) {
            icon = groupIcon
        } else {
            icon=file.map{NSWorkspace.shared.icon(forFile:$0.path)} ?? NSImage(systemSymbolName:"doc.text.fill",accessibilityDescription:nil)!
        }
        proxy = anchor == nil || targets.count > 1
        let fallback = demo ? NSPoint(x: frame.midX + 100, y: frame.midY) : NSEvent.mouseLocation
        let raw = anchor ?? fallback
        let local = NSPoint(x: raw.x - frame.minX, y: raw.y - frame.minY)
        if anchor != nil && targets.count == 1 {
            target = local
        } else {
            target = NSPoint(x: clamp(local.x, bounds.minX + 105, bounds.maxX - 105),
                             y: clamp(local.y, bounds.minY + 95, bounds.maxY - 105))
        }
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        iconSide = !proxy && file?.deletingLastPathComponent().path == desktop?.path ? 60 : 49
        let iconArea = NSRect(x: target.x - 62, y: target.y - 50, width: 124, height: 83)
        let offset = min(max(145, bounds.width * 0.28), 450) * CGFloat.random(in: 0.85...1.15)
        placement = ScenePlacement(target: target, protectedTarget: iconArea, in: bounds,
                                   startDistance: offset, startHeightOffset: .random(in: -40...40))
        scale = placement.scale
        stop = placement.stop
        approachStop = placement.approachStop
        start = placement.start
        end = NSPoint(x: start.x, y: stop.y)
        trash = NSPoint(x: bounds.maxX - 42, y: bounds.minY + 47)
        view=SceneView(frame:NSRect(origin:.zero,size:frame.size))
        window=NSPanel(contentRect:frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        super.init()
        facing=placement.facing;position=start
        window.isReleasedWhenClosed=false;window.contentView=view;view.scene=self
        prop=image("poop/000.png")
        window.backgroundColor = .clear;window.isOpaque=false;window.hasShadow=false
        window.level = .floating; window.ignoresMouseEvents=true
        window.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        window.orderFrontRegardless()
        started=clock()
        let first = (0..<(counts["walk"] ?? 28)).compactMap{image(String(format:"walk/%03d.png",$0))}
        cache["walk"]=first
        started=clock()
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            for clip in ["look","laugh","point","eat","squat","depart","leaveStart"] {
                guard self != nil else{return}
                let frames=(0..<(counts[clip] ?? 0)).compactMap{image(String(format:"%@/%03d.png",clip,$0))}
                DispatchQueue.main.async {[weak self] in self?.cache[clip]=frames}
            }
        }
        link=view.displayLink(target:self,selector:#selector(tick))
        link?.add(to:.main,forMode:.common)
    }
    func showBubble(_ message:String, error:Bool=false){
        bubble?.close()
        let size = ConfirmationCard.size
        let frame = placement.confirmationFrame(size: size, in: visible)
            .offsetBy(dx: screen.minX, dy: screen.minY)
        let panel = Bubble(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true

        let titleFont = NSFont.systemFont(ofSize: 16, weight: .semibold)
        let labelWidth = (message as NSString).size(withAttributes: [.font: titleFont]).width
        let showsEyes = !error && labelWidth <= size.width - 62
        let titleWidth = min(ceil(labelWidth) + 14, size.width - 32)
        let groupX = (size.width - titleWidth - (showsEyes ? 26 : 0)) / 2
        let tailX = screen.minX + stop.x - frame.minX
        let card = ConfirmationCard(frame: NSRect(origin: .zero, size: size), tailX: tailX,
                                    eyesX: showsEyes ? groupX : nil)
        let title = NSTextField(labelWithString: message)
        title.frame = NSRect(x: groupX + (showsEyes ? 26 : 0), y: 72, width: titleWidth, height: 22)
        title.font = titleFont
        title.textColor = ConfirmationCard.titleColor
        title.alignment = .center
        title.lineBreakMode = .byTruncatingTail
        card.addSubview(title)

        let cancel = ConfirmationButton(title: error ? "关闭" : "取消", target: self, action: #selector(cancelScene))
        cancel.frame = NSRect(x: error ? (size.width - 103) / 2 : 17, y: 28, width: 103, height: 32)
        cancel.isBordered = false
        cancel.focusRingType = .exterior
        cancel.keyEquivalent = "\u{1b}"
        card.addSubview(cancel)
        if !error {
            let confirm = ConfirmationButton(title: "确定", target: self, action: #selector(confirm))
            confirm.frame = NSRect(x: 130, y: 28, width: 110, height: 32)
            confirm.primary = true
            confirm.isBordered = false
            confirm.focusRingType = .exterior
            if demo { confirm.keyEquivalent = "\r" }
            card.addSubview(confirm)
            cancel.nextKeyView = confirm
            confirm.nextKeyView = cancel
        }
        panel.contentView = card
        if !demo {
            panel.initialFirstResponder = cancel
            panel.defaultButtonCell = nil
        }
        bubble = panel
        panel.invalidateShadow()
        panel.makeKeyAndOrderFront(nil)
    }
    @objc func confirm() {
        guard phase == "wait" else { return }
        bubble?.close()
        change("prepareEat")
        recycle()
    }

    private func beginSwallowing() {
        change("eat")
        play("eat", 0)
        view.needsDisplay = true
    }
    @objc func cancelScene(){guard phase=="wait" || phase=="error" else{return};finish()}
    func effect(_ name:String) {
        guard SoundEffects.enabled else { return }
        guard let path=Bundle.main.url(forResource:name,withExtension:"wav",subdirectory:"audio") else{return}
        if sounds[name]==nil {sounds[name]=NSSound(contentsOf:path,byReference:true)}
        sounds[name]?.stop()
        sounds[name]?.play()
    }
    func stopSoundEffects() {
        for sound in sounds.values where sound.isPlaying {
            sound.stop()
        }
    }

    func cue(_ key:String,at time:CGFloat,sound:String) {
        if t>=time,phaseCues.insert(key).inserted {effect(sound)}
    }
    func footfalls() {
        for (i,time) in feet.enumerated() {
            cue("step\(i)",at:time,sound:i%2==0 ? "stepA":"stepB")
        }
    }
    func change(_ next:String) {
        phase=next;started=clock();t=0;phaseCues.removeAll(keepingCapacity:true)
        if next=="laugh" || next=="burp" {effect(next)}
    }
    func clock() -> CFTimeInterval { CACurrentMediaTime() }
    func finish() {
        link?.invalidate()
        link = nil
        stopSoundEffects()
        bubble?.close()
        window.close()
        done?()
    }
    func play(_ clip:String,_ frame:Int) {

        if cache[clip]==nil{
            cache[clip]=(0..<(counts[clip] ?? 1)).compactMap{image(String(format:"%@/%03d.png",clip,$0))}
        }
        let frames=cache[clip] ?? []
        frog=frames.isEmpty ? nil : frames[clampIndex(frame,frames.count)]
    }
    func clampIndex(_ index:Int,_ count:Int)->Int{ max(0,min(count-1,index)) }
    func recycle() {
        if demo {
            beginSwallowing()
            return
        }
        guard trashTargets.allSatisfy({ $0.stillMatchesSelection() }) else {
            change("error")
            showBubble("所选项目已移动或变更", error: true)
            return
        }

        let urls = trashTargets.map(\.url)
        NSWorkspace.shared.recycle(urls) { [weak self] moved, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let completed = urls.filter { moved[$0] != nil }.count
                guard completed == urls.count else {
                    let message = completed == 0
                        ? "无法移入废纸篓"
                        : "已移入 \(completed) 项，\(urls.count - completed) 项失败"
                    self.change("error")
                    self.showBubble(message, error: true)
                    return
                }
                self.beginSwallowing()
            }
        }
    }
    @objc func tick(){
        t=CGFloat(clock()-started)
        let index=Int(t*30)
        switch phase {
        case "walk":
            footfalls()
            position=blend(start,approachStop,min(1,t/2.9));play("walk",(1+Int(min(t/2.9,1)*CGFloat((counts["walk"] ?? 28)*2)))%(counts["walk"] ?? 28))
            if t>=2.9{change("look")}
        case "look","laugh","point","squat":
            play(phase,index)
            if phase=="look" {
                cue("lastStep",at:0.38,sound:"stepB")
                let u=clamp(t/(CGFloat(counts["look"] ?? 1)/30*0.62),0,1)
                position=blend(approachStop,stop,1-(1-u)*(1-u))
            }
            if phase=="squat" {
                cue("strain",at:CGFloat(dropFrame-12)/30,sound:"strain")
                cue("release",at:CGFloat(dropFrame)/30,sound:"release")
            }
            if phase=="squat",index>=landingFrame,!didLandProp {
                didLandProp=true
                effect("pop")
            }
            if index >= (counts[phase] ?? 0) {
                switch phase {
                case "look":change("laugh")
                case "laugh":change("point")
                case "point":
                    play("point", (counts["point"] ?? 1) - 1)
                    change("wait")
                    showBubble(trashTargets.count > 1 ? "确定移入这 \(trashTargets.count) 个项目？" : "确定是这个吗？")
                default:change("exit");play("leaveStart",0)
                }
            }
        case "wait":
            if demo && t>0.85 && !demoConfirmed{demoConfirmed=true;confirm()}
        case "eat":
            play("eat", index)
            cue("swallow", at: swallowTime, sound: "gulp")
            cue("belch", at: burpTime, sound: "burp")
            if index >= (counts["eat"] ?? 32) {
                change("squat")
                play("squat", 0)
            }
        case "exit":
            footfalls()
            cue("arriveBin",at:binArrival,sound:"bin")
            let turnDuration: CGFloat = 7.0 / 30.0
            let moveProgress = clamp((t-turnDuration)/(2.9-turnDuration),0,1)
            let ramp = clamp(moveProgress/0.09,0,1)
            position=blend(stop,end,moveProgress * ramp * (2-ramp));alpha=clamp((2.9-t)/0.55,0,1)
            let entryFrames = counts["leaveStart"] ?? 12
            if index<entryFrames {
                play("leaveStart",index)
            } else {
                let cycleFrames = counts["depart"] ?? 40
                play("depart",(index-entryFrames)%cycleFrames)
            }
            if t>=2.9 {finish();return}
        default:break
        }
        view.needsDisplay=true
    }
    func draw(){
        guard let ctx=NSGraphicsContext.current?.cgContext else{return}
        let isEating = phase == "eat"
        let showProxy = proxy && ["walk", "look", "laugh", "point", "wait", "prepareEat"].contains(phase)
        if (isEating && t > iconLiftTime && t < swallowTime) || showProxy {
            // Finder may finish repainting after the move callback. Only show the traveling icon.
            let flight = isEating ? clamp((t - iconLiftTime) / (swallowTime - iconLiftTime), 0, 1) : 0
            let progress = flight * (0.18 + flight * (2.64 - 1.82 * flight))
            let mouth = NSPoint(x: stop.x + facing * scale * 0.153, y: stop.y + scale * 0.53)
            let point = blend(target, mouth, progress)
            let side = iconSide * (1 - progress * 0.94)
            let rise = sin(progress * .pi) * scale * 0.073
            let reveal = isEating ? clamp((t - iconLiftTime) / 0.065, 0, 1) : 1
            let mouthFade = 1 - clamp((progress - 0.77) / 0.23, 0, 1)
            icon.draw(in: NSRect(x: point.x - side / 2, y: point.y - side / 2 + rise, width: side, height: side),
                      from: .zero, operation: .sourceOver, fraction: reveal * mouthFade)
            if showProxy {
                let targetName = trashTargets.count > 1
                    ? "\(trashTargets.count) 个项目"
                    : trashTargets.first?.url.lastPathComponent ?? "动画预览.pdf"
                let s = targetName as NSString
                let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:11,weight:.medium),.foregroundColor:NSColor.white]
                let label=s.boundingRect(with:NSSize(width:150,height:16),options:[.truncatesLastVisibleLine],attributes:attrs)
                let box=NSRect(x:point.x-label.width/2-6,y:point.y-44,width:label.width+12,height:18)
                NSColor.black.withAlphaComponent(0.7).setFill();NSBezierPath(roundedRect:box,xRadius:5,yRadius:5).fill()
                s.draw(with:box.insetBy(dx:6,dy:2),options:[.truncatesLastVisibleLine],attributes:attrs)
            }
        }
        if phase=="exit" || (phase=="squat" && t>=CGFloat(dropFrame)/30) {
            let progress=phase=="exit" ? clamp((t-binFlightStart)/(binArrival-binFlightStart),0,1) : 0
            let p=progress*progress*(3-2*progress)
            if phase=="exit",let symbol=NSImage(systemSymbolName:"trash.fill",accessibilityDescription:nil){
                NSColor.black.withAlphaComponent(0.56).setFill()
                NSBezierPath(roundedRect:NSRect(x:trash.x-26,y:trash.y-21,width:52,height:46),xRadius:12,yRadius:12).fill()
                symbol.draw(in:NSRect(x:trash.x-12,y:trash.y-11,width:24,height:25))
            }
            // Anchor measured from the gap between the planted feet in the landing frame.
            let spawn=NSPoint(x:stop.x+facing*scale*(-0.031901),y:stop.y+scale*(0.010052))
            let spot=blend(spawn,trash,p)
            let size=scale*0.40*(1-0.75*p*p*p)
            let drop=clamp((t*30-CGFloat(dropFrame))/CGFloat(landingFrame-dropFrame),0,1)
            let dropHeight=phase=="squat" ? scale*0.20*(1-drop*drop) : 0
            let sinceLanding=t-CGFloat(landingFrame)/30
            let compression:CGFloat
            if phase=="squat",sinceLanding>=0 {
                let press=clamp(sinceLanding/0.045,0,1)
                let release=clamp((sinceLanding-0.045)/0.16,0,1)
                compression=0.18*press*(1-release*release*(3-2*release))
            } else {
                compression=0
            }
            if p<1,let prop{
                let width=size*(1+0.34*compression)
                let height=size*(1-compression)
                let opacity=phase=="squat" ? 0.12+0.16*drop : 0.26*(1-p)
                NSColor.black.withAlphaComponent(opacity).setFill()
                NSBezierPath(ovalIn:NSRect(x:spot.x-size*0.26,y:spot.y+size*0.013,width:size*0.52,height:size*0.069)).fill()
                prop.draw(in:NSRect(x:spot.x-width/2,y:spot.y-height*0.115+dropHeight,width:width,height:height))
            }
        }
        if let frog {
            ctx.saveGState();ctx.translateBy(x:position.x,y:position.y);ctx.scaleBy(x:facing,y:1)
            frog.draw(in:NSRect(x:-scale/2,y:-scale*0.085,width:scale,height:scale),from:.zero,operation:.sourceOver,fraction:alpha)
            ctx.restoreGState()
        }
    }
}
final class Delegate:NSObject,NSApplicationDelegate {
    var scene:Scene?
    var item:NSStatusItem?
    func applicationDidFinishLaunching(_ note:Notification){
        NSApp.servicesProvider=self
        NSUpdateDynamicServices()
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item?.button?.image=NSImage(systemSymbolName:"trash.circle",accessibilityDescription:"奶蛙删除器")
        let menu=NSMenu()
        menu.addItem(withTitle:"播放动画预览",action:#selector(preview),keyEquivalent:"")
        let sound = menu.addItem(withTitle: "播放音效", action: #selector(toggleSoundEffects(_:)), keyEquivalent: "")
        sound.state = SoundEffects.enabled ? .on : .off
        menu.addItem(withTitle:"使用说明",action:#selector(showUsageGuide),keyEquivalent:"")
        menu.addItem(withTitle:"Finder 右键扩展设置…",action:#selector(finderExtensionSettings),keyEquivalent:"")
        menu.addItem(withTitle:"退出奶蛙删除器",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        for entry in menu.items where entry.action != #selector(NSApplication.terminate(_:)){entry.target=self}
        item?.menu=menu
        if CommandLine.arguments.contains("--preview") {
            preview()
        } else if !UserDefaults.standard.bool(forKey: "hasSeenUsageGuide") {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.scene == nil else { return }
                self.showUsageGuide()
            }
        }
    }
    @objc func showUsageGuide() {
        let alert = NSAlert()
        alert.messageText = "怎么喂给奶蛙？"
        alert.informativeText = """
        在 Finder 中右键选中的文件或文件夹，点「喂给奶蛙……」。
        如果没看到，在奶蛙菜单栏打开「Finder 右键扩展设置…」启用扩展，也可以查看右键菜单里的「服务」。
        系统自带的删除照常工作。
        """
        alert.addButton(withTitle: "知道了")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        UserDefaults.standard.set(true, forKey: "hasSeenUsageGuide")
    }
    @objc func finderExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    @objc func preview() { launch([], demo: true) }

    @objc func toggleSoundEffects(_ sender: NSMenuItem) {
        SoundEffects.enabled.toggle()
        sender.state = SoundEffects.enabled ? .on : .off
        if !SoundEffects.enabled {
            scene?.stopSoundEffects()
        }
    }

    private func launch(_ targets: [TrashTarget], demo: Bool, click: FinderClick? = nil) {
        guard scene == nil else { return }
        scene = Scene(targets: targets, demo: demo, click: click)
        scene?.done = { [weak self] in self?.scene = nil }
    }

    @objc func summon(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>?) {
        let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        let paths = pasteboard.propertyList(forType: .init("NSFilenamesPboardType")) as? [String] ?? []
        guard let contents = TrashTarget.selection(fileURLs: fileURLs, legacyPaths: paths) else {
            error?.pointee = "选中的项目包含无效路径。"
            return
        }
        let click = FinderClick(pasteboard: pasteboard)
        error?.pointee = summon(contents, click: click).map { $0 as NSString }
    }

    private func summon(_ urls: [URL], click: FinderClick?) -> String? {
        guard scene == nil else { return "奶蛙正在处理上一组选中的项目。" }
        guard !urls.isEmpty else { return "请在 Finder 中选中要移入废纸篓的项目。" }

        var targets: [TrashTarget] = []
        var selectedPaths = Set<String>()
        for url in urls {
            guard let target = TrashTarget(url) else { return "有选中的项目已移动或无法访问。" }
            if selectedPaths.insert(target.url.path).inserted {
                targets.append(target)
            }
        }
        launch(targets, demo: false, click: click)
        return scene == nil ? "无法在当前屏幕上打开奶蛙。" : nil
    }
}
let delegate=Delegate()
app.setActivationPolicy(.accessory)
app.delegate=delegate
app.run()
