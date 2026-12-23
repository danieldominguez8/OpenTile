import CryptoKit
import Foundation
let args=CommandLine.arguments
let key=try Curve25519.Signing.PublicKey(rawRepresentation:Data(base64Encoded:try String(contentsOfFile:args[1],encoding:.utf8).trimmingCharacters(in:.whitespacesAndNewlines))!)
let data=try Data(contentsOf:URL(fileURLWithPath:args[2]))
guard let signature=Data(base64Encoded:args[3]),key.isValidSignature(signature,for:data) else {exit(1)}
print("Verified archive signature")
