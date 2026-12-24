// The Swift standard library looks characters up in Unicode tables that would
// take half an app's memory. These answers replace them:
//
// - No character has another spelling. Strings are equal when their characters
//   are the same ones: "é" written as one character is not "e" and an accent.
// - Every Unicode scalar is a Character of its own. "é" as two scalars and
//   emoji joined from several count as more than one.

@c(_swift_stdlib_getNormData)
public func pebbleNormData(_ scalar: UInt32) -> UInt16 { 0 }

@c(_swift_stdlib_getComposition)
public func pebbleComposition(_ first: UInt32, _ second: UInt32) -> UInt32 { .max }

@c(_swift_stdlib_getDecompositionEntry)
public func pebbleDecompositionEntry(_ scalar: UInt32) -> UInt32 { 0 }

@c(_swift_stdlib_getGraphemeBreakProperty)
public func pebbleGraphemeBreakProperty(_ scalar: UInt32) -> UInt8 { 0 }

@c(_swift_stdlib_isInCB_Consonant)
public func pebbleIsConsonant(_ scalar: UInt32) -> Bool { false }

@c(_swift_stdlib_isExtendedPictographic)
public func pebbleIsPictographic(_ scalar: UInt32) -> Bool { false }

// Never read: no character has a decomposition.
@_silgen_name("_swift_stdlib_nfd_decompositions")
nonisolated(unsafe) public var pebbleDecompositions: UnsafePointer<UInt8>? = nil
