import Foundation

// The older recorder writes mono Microsoft ADPCM (WAVE format tag 2).
// Decode just that profile in memory. Other formats go to the system player.
enum BadgeWave {
    static func pcm(_ samples:Data, rate:Int) -> Data {
        var output = Data()
        func text(_ value:String) { output.append(contentsOf:value.utf8) }
        func number(_ value:Int, _ width:Int) {
            for i in 0..<width { output.append(UInt8(truncatingIfNeeded:value >> (8*i))) }
        }
        text("RIFF"); number(36+samples.count,4); text("WAVEfmt "); number(16,4)
        number(1,2); number(1,2); number(rate,4); number(rate*2,4); number(2,2); number(16,2)
        text("data"); number(samples.count,4); output.append(samples)
        return output
    }
    static func playable(_ raw:Data) throws -> Data {
        guard raw.count >= 22, raw.starts(with:"RIFF".utf8),
              raw[8..<16].elementsEqual("WAVEfmt ".utf8) else { return raw }
        func u16(_ i:Int) -> Int { Int(raw[i]) | (Int(raw[i+1]) << 8) }
        func s16(_ i:Int) -> Int { Int(Int16(truncatingIfNeeded:u16(i))) }
        func u32(_ i:Int) -> Int { u16(i) | (u16(i+2) << 16) }
        guard u16(20) == 2 else { return raw }
        let invalid = Issue(tr("files.unsupported"))
        guard raw.count >= 70, u32(16) >= 50, u16(22) == 1, u16(34) == 4,
              u16(40) == 7, [8000,16000].contains(u32(24)) else { throw invalid }
        let block = u16(32), samples = u16(38)
        guard (8...8192).contains(block), samples == (block - 7)*2 + 2 else { throw invalid }
        var offset = 12
        while offset + 8 <= raw.count {
            let length = u32(offset+4)
            guard offset + 8 + length <= raw.count else { throw invalid }
            if raw[offset..<offset+4].elementsEqual("data".utf8) {
                guard length > 0, length % block == 0 else { throw invalid }
                guard length / block * samples <= 48 * 1024 * 1024 else { throw Issue(tr("files.tooLarge")) }
                let adapt = [230,230,230,230,307,409,512,614,768,614,512,409,307,230,230,230]
                var audio = Data(capacity:length / block * samples * 2)
                func emit(_ sample:Int) {
                    audio.append(UInt8(truncatingIfNeeded:sample))
                    audio.append(UInt8(truncatingIfNeeded:sample >> 8))
                }
                let start = offset + 8
                for base in stride(from:start,to:start + length,by:block) {
                    try Task.checkCancellation()
                    let predictor = Int(raw[base])
                    guard predictor < 7 else { throw invalid }
                    let a = s16(42 + 4*predictor), b = s16(44 + 4*predictor)
                    var delta = s16(base+1), recent = s16(base+3), previous = s16(base+5)
                    emit(previous); emit(recent)
                    func step(_ code:Int) {
                        let residual = (code < 8 ? code : code-16)*delta
                        let value = (a*recent + b*previous)/256 + residual
                        previous = recent
                        recent = Int(Int16(clamping:value))
                        emit(recent)
                        delta = max(16,min(Int(Int32.max),delta*adapt[code]/256))
                    }
                    for i in (base+7)..<(base+block) {
                        let pair = Int(raw[i])
                        step(pair >> 4); step(pair & 15)
                    }
                }
                return pcm(audio, rate:u32(24))
            }
            offset += 8 + length + (length % 2)
        }
        throw invalid
    }
}
