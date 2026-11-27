import Accelerate
import Foundation

public struct PitchEstimate: Sendable, Equatable {
    public let frequency: Double
    /// 1 − YIN aperiodicity at the chosen lag. ~0.9+ for clean voice, low for noise.
    public let confidence: Double
    public let rmsDB: Float
}

/// YIN fundamental-frequency estimator (de Cheveigné & Kawahara, 2002),
/// vectorised with vDSP. Not thread-safe: use one instance per thread/queue.
public final class YINDetector {
    public let sampleRate: Double
    public let windowSize: Int
    public var threshold: Float
    public var minFrequency: Double
    public var maxFrequency: Double
    /// Frames quieter than this are treated as silence.
    public var silenceThresholdDB: Float
    /// Reject frames whose best CMND dip is above this (unvoiced / noise).
    public var maxAperiodicity: Float = 0.35

    private var diff: [Float]
    private var cmnd: [Float]

    public init(sampleRate: Double,
                windowSize: Int = 2048,
                threshold: Float = 0.12,
                minFrequency: Double = 60,
                maxFrequency: Double = 1500,
                silenceThresholdDB: Float = -55) {
        self.sampleRate = sampleRate
        self.windowSize = windowSize
        self.threshold = threshold
        self.minFrequency = minFrequency
        self.maxFrequency = maxFrequency
        self.silenceThresholdDB = silenceThresholdDB
        diff = [Float](repeating: 0, count: windowSize / 2)
        cmnd = [Float](repeating: 1, count: windowSize / 2)
    }

    /// Analyses the last `windowSize` samples of `samples`.
    public func detect(_ samples: [Float]) -> PitchEstimate? {
        guard samples.count >= windowSize else { return nil }
        let n = windowSize
        let half = n / 2
        let offset = samples.count - n

        return samples.withUnsafeBufferPointer { buf -> PitchEstimate? in
            let x = buf.baseAddress! + offset

            var rms: Float = 0
            vDSP_rmsqv(x, 1, &rms, vDSP_Length(n))
            let db = 20 * log10(max(rms, 1e-9))
            guard db >= silenceThresholdDB else { return nil }

            let tauMin = max(2, Int(sampleRate / maxFrequency))
            let tauMax = min(half - 2, Int(sampleRate / minFrequency))
            guard tauMax > tauMin + 2 else { return nil }

            // Difference function d(τ) = e(0) + e(τ) − 2·r(τ), each over `half` samples.
            var e0: Float = 0
            vDSP_svesq(x, 1, &e0, vDSP_Length(half))
            var eTau = e0
            diff[0] = 0
            for tau in 1...(tauMax + 1) {
                let add = x[tau + half - 1], sub = x[tau - 1]
                eTau += add * add - sub * sub
                var r: Float = 0
                vDSP_dotpr(x, 1, x + tau, 1, &r, vDSP_Length(half))
                diff[tau] = max(0, e0 + eTau - 2 * r)
            }

            // Cumulative mean normalised difference.
            cmnd[0] = 1
            var running: Float = 0
            for tau in 1...(tauMax + 1) {
                running += diff[tau]
                cmnd[tau] = running > 0 ? diff[tau] * Float(tau) / running : 1
            }

            // Absolute threshold: first dip below threshold, then walk to its local minimum.
            var best = -1
            var tau = tauMin
            while tau <= tauMax {
                if cmnd[tau] < threshold {
                    while tau + 1 <= tauMax, cmnd[tau + 1] < cmnd[tau] { tau += 1 }
                    best = tau
                    break
                }
                tau += 1
            }
            if best < 0 {
                // No dip under threshold: fall back to the global minimum if it is periodic enough.
                var minVal: Float = .greatestFiniteMagnitude
                for t in tauMin...tauMax where cmnd[t] < minVal { minVal = cmnd[t]; best = t }
                guard minVal <= maxAperiodicity else { return nil }
            }

            // Octave-up guard: a low voice through a phone mic often has weak odd harmonics, so the
            // signal almost repeats every *half* period and YIN's first dip lands an octave too high.
            // If the dip at 2× (or 3×) the lag is much cleaner, the true pitch is that lower one.
            // A genuinely high note is about equally periodic at both lags (noise affects both alike).
            for multiple in [2, 3] {
                let target = best * multiple
                guard target + 2 <= tauMax else { continue }
                var low = target - max(2, target / 30), lowVal = cmnd[low]
                for t in (target - max(2, target / 30))...min(tauMax, target + max(2, target / 30)) where cmnd[t] < lowVal {
                    low = t; lowVal = cmnd[t]
                }
                if cmnd[best] > 0.02, lowVal < cmnd[best] * 0.5 {
                    best = low
                    break
                }
            }

            // Parabolic interpolation around the dip for sub-sample accuracy.
            var refined = Double(best)
            if best > 1, best < tauMax {
                let s0 = Double(cmnd[best - 1]), s1 = Double(cmnd[best]), s2 = Double(cmnd[best + 1])
                let denom = s0 - 2 * s1 + s2
                if abs(denom) > 1e-12 { refined += (s0 - s2) / (2 * denom) }
            }
            let f = sampleRate / refined
            guard f >= minFrequency * 0.95, f <= maxFrequency * 1.05 else { return nil }
            return PitchEstimate(frequency: f, confidence: Double(1 - cmnd[best]), rmsDB: db)
        }
    }
}
