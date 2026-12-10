import Foundation

/// How many times longer `work` takes for `large` than for `small`. Counts only the time this thread had a processor
/// for itself, and the best of several turns, so that it does not matter what else the Mac is doing.
func growth(from small: Int, to large: Int, _ work: (Int) -> Void) -> Double {
    func time(_ n: Int) -> UInt64 {
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        work(n)
        return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start
    }
    var best: (small: UInt64, large: UInt64) = (.max, .max)
    for _ in 0..<5 { best = (min(best.small, time(small)), min(best.large, time(large))) }
    return Double(best.large) / Double(max(best.small, 1))
}
