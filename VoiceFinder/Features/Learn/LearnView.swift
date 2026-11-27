import SwiftData
import SwiftUI
import VoiceCore

/// The vertical lesson path.
struct LearnView: View {
    @Environment(\.modelContext) private var ctx
    @Query private var profiles: [UserProfile]
    private var user: UserProfile? { profiles.first(where: \.isActive) ?? profiles.first }
    private var results: [VoiceResult] { user?.results ?? [] }
    private var records: [LessonRecord] { user?.records ?? [] }
    private var skills: [SkillStat] { user?.skills ?? [] }

    @State private var playing: Lesson?
    @State private var showDiscovery = false

    private var passed: Set<String> { Set(records.filter(\.passed).map(\.lessonID)) }
    private var currentLessonID: String? {
        Curriculum.allLessons.first { !passed.contains($0.id) && Curriculum.isUnlocked($0.id, passed: passed) }?.id
    }

    var body: some View {
        let profile = user
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    if results.isEmpty { voiceTestBanner }
                    if skills.count >= 3 { reviewCard }
                    ForEach(Curriculum.units) { unit in
                        unitSection(unit)
                    }
                    Text("More units coming soon").font(.vf(14, .bold)).foregroundStyle(Color.vfTextFaint)
                        .padding(.vertical, 30)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 8)
            }
            .safeAreaInset(edge: .top) { topBar(profile) }
            .onAppear {
                #if DEBUG
                if let id = DebugArgs.value("-openLesson"), playing == nil { playing = Curriculum.lesson(id: id) }
                if DebugArgs.has("-openDiscovery") { showDiscovery = true }
                #endif
                if let id = currentLessonID {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        withAnimation { proxy.scrollTo(id, anchor: .center) }
                    }
                }
            }
        }
        .screenBackground()
        .fullScreenCover(item: $playing) { lesson in
            LessonPlayerView(lesson: lesson, profile: results.first?.profile ?? .placeholder)
        }
        .fullScreenCover(isPresented: $showDiscovery) {
            DiscoveryFlowView(onFinish: { _ in showDiscovery = false })
        }
    }

    private func topBar(_ p: UserProfile?) -> some View {
        HStack(spacing: 14) {
            if let p { ProfileButton(profile: p) }
            if let p { RankChip(rank: p.rank) }
            Spacer()
            StatBadge(icon: "flame.fill", value: "\(p?.currentStreak ?? 0)",
                      color: (p?.practisedToday ?? false) ? .vfOrange : .vfTextFaint)
            StatBadge(icon: "star.fill", value: "\(p?.xp ?? 0)", color: .vfGold, unit: "XP")
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.vertical, 10)
        .background(Color.vfBackground.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { Rectangle().fill(Color.vfStroke).frame(height: 1) }
    }

    private var voiceTestBanner: some View {
        Card(fill: .vfBlueDeep) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Personalise your lessons").font(.vf(20, .heavy)).foregroundStyle(.white)
                Text("Take the 2-minute voice test so every exercise sits in your range. Until then we use a middle range.")
                    .font(.vf(15, .semibold)).foregroundStyle(Color.vfTextDim)
                Button("Find my voice") { showDiscovery = true }.buttonStyle(.chunky(.primary, height: 48))
            }
        }
    }

    private var reviewCard: some View {
        let weak = user.map(ProgressStore.weakestKinds) ?? []
        return Button {
            playing = Curriculum.review(weakest: weak, seed: Int(Date().timeIntervalSince1970 / 86_400))
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "dumbbell.fill").font(.vf(24, .heavy)).foregroundStyle(.black)
                    .frame(width: 52, height: 52).background(Circle().fill(Color.vfGold))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Practice weak spots").font(.vf(18, .heavy)).foregroundStyle(.white)
                    Text(weak.prefix(2).map(\.displayName).joined(separator: " · "))
                        .font(.vf(14, .semibold)).foregroundStyle(Color.vfTextDim)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.vf(16, .heavy)).foregroundStyle(Color.vfTextFaint)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.vfCard)
                .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).strokeBorder(Color.vfGold.opacity(0.35), lineWidth: 2)))
        }
        .buttonStyle(.plain)
    }

    private func unitSection(_ unit: LessonUnit) -> some View {
        let unlocked = unit.lessons.contains { Curriculum.isUnlocked($0.id, passed: passed) }
        return VStack(spacing: 26) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Unit \(unit.id)").font(.vf(13, .heavy)).textCase(.uppercase).tracking(1.2)
                        .foregroundStyle(.white.opacity(0.75))
                    Text(unit.title).font(.vf(24, .heavy)).foregroundStyle(.white)
                    Text(unit.subtitle).font(.vf(14, .semibold)).foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Image(systemName: unitSymbol(unit)).font(.system(size: 34, weight: .heavy)).foregroundStyle(.white.opacity(0.9))
            }
            .padding(18)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(unlocked ? Color.vfBlueDark : Color.vfStroke).offset(y: 5)
                    RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(unlocked ? Color.vfBlue : Color.vfCardRaised)
                }
            )
            .padding(.bottom, 5)

            ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                LessonNode(lesson: lesson,
                           state: state(of: lesson),
                           best: records.first { $0.lessonID == lesson.id }?.bestScore,
                           index: i) { SoundFX.play(.select); playing = lesson }
                    .offset(x: zigzag(i))
                    .id(lesson.id)
            }
        }
    }

    private func state(of lesson: Lesson) -> LessonNode.NodeState {
        if passed.contains(lesson.id) { return .done }
        if lesson.id == currentLessonID { return .current }
        return Curriculum.isUnlocked(lesson.id, passed: passed) ? .open : .locked
    }

    private func zigzag(_ i: Int) -> CGFloat { [0, 60, 0, -60][i % 4] }

    private func unitSymbol(_ unit: LessonUnit) -> String {
        let symbols: [String: String] = [
            "Warm Up": "waveform", "Echo": "ear.fill", "Little Steps": "stairs", "First Notes": "music.note",
            "Steps & Leaps": "arrow.up.and.down", "Scales & Arpeggios": "chart.bar.fill", "Melodies": "music.quarternote.3",
            "Loud & Soft": "speaker.wave.3.fill", "Expand Your Range": "arrow.up.and.down.circle.fill",
            "Melody Builder": "music.note.list", "Agility": "hare.fill", "Vibrato": "water.waves",
            "Big Intervals": "arrow.up.forward", "Stamina & Control": "lungs.fill",
        ]
        return symbols[unit.title] ?? "music.note"
    }
}

struct LessonNode: View {
    enum NodeState { case locked, open, current, done }
    let lesson: Lesson
    let state: NodeState
    let best: Int?
    let index: Int
    let action: () -> Void
    @State private var bounce = false

    var body: some View {
        VStack(spacing: 8) {
            if state == .current {
                Text("Start")
                    .font(.vf(15, .heavy)).textCase(.uppercase).foregroundStyle(Color.vfBlue)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.white))
                    .offset(y: bounce ? -4 : 2)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: bounce)
                    .onAppear { bounce = true }
            }
            Button(action: action) {
                Image(systemName: symbol).font(.system(size: 30, weight: .heavy, design: .rounded))
            }
            .buttonStyle(NodeStyle(face: face, lip: lip, iconColor: iconColor, size: lesson.isCheckpoint ? 86 : 76))
            .disabled(state == .locked)
            .overlay {
                if state == .current {
                    Circle().strokeBorder(Color.vfBlue.opacity(0.35), lineWidth: 7)
                        .frame(width: 104, height: 104).offset(y: 2).allowsHitTesting(false)
                }
            }

            Text(lesson.title).font(.vf(14, .heavy)).foregroundStyle(state == .locked ? Color.vfTextFaint : .white)
            if let best, state == .done {
                Text("Best \(best)").font(.vf(12, .bold)).foregroundStyle(Color.vfGold)
            }
        }
    }

    private var symbol: String {
        switch state {
        case .locked: "lock.fill"
        case .done: lesson.isCheckpoint ? "trophy.fill" : "checkmark"
        case .open, .current: lesson.isCheckpoint ? "trophy.fill" : (lesson.items.first?.kind.symbol ?? "star.fill")
        }
    }
    private var face: Color {
        switch state {
        case .locked: .vfCardRaised
        case .done: lesson.isCheckpoint ? .vfGold : .vfBlue
        case .open, .current: .vfBlue
        }
    }
    private var lip: Color {
        switch state {
        case .locked: .vfStroke
        case .done: lesson.isCheckpoint ? .vfGoldDark : .vfBlueDark
        case .open, .current: .vfBlueDark
        }
    }
    private var iconColor: Color {
        switch state {
        case .locked: .vfTextFaint
        case .done: lesson.isCheckpoint ? .black : .white
        default: .white
        }
    }
}

private struct NodeStyle: ButtonStyle {
    let face: Color, lip: Color, iconColor: Color, size: CGFloat
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        ZStack {
            Ellipse().fill(lip).frame(width: size, height: size * 0.92).offset(y: 7)
            Ellipse().fill(face).frame(width: size, height: size * 0.92).offset(y: pressed ? 7 : 0)
                .overlay(Ellipse().fill(.white.opacity(0.16)).frame(width: size * 0.55, height: size * 0.22)
                    .offset(x: -size * 0.08, y: -size * 0.26 + (pressed ? 7 : 0)))
            configuration.label.foregroundStyle(iconColor).offset(y: pressed ? 7 : 0)
        }
        .frame(width: size, height: size + 7)
        .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
        .onChange(of: pressed) { _, now in if now { Haptics.tap() } }
    }
}
