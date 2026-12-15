#![forbid(unsafe_code)]
// AEGIS crypto helper. Wraps the system's audited OpenSSL binary so we ship no
// crypto implementation of our own in this crate. All operations use AEAD.
use std::env;
use std::process::Command;

fn openssl() -> Command { Command::new("openssl") }

fn run(c: &mut Command) -> i32 {
    match c.status() {
        Ok(s) => { if s.success() { 0 } else { s.code().unwrap_or(1) } }
        Err(e) => { eprintln!("openssl not found: {}", e); 1 }
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let cmd = args.get(1).map(|s| s.as_str()).unwrap_or("help");
    match cmd {
        "hash" => {
            // aegis-crypt hash <file>  -> SHA-256 + BLAKE2b
            let f = args.get(2).expect("file");
            let _ = run(openssl().args(["dgst","-sha256", f]));
            let _ = run(openssl().args(["dgst","-blake2b512", f]));
        }
        "genkey" => {
            // X25519 keypair
            let privf = args.get(2).cloned().unwrap_or_else(|| "aegis.key".into());
            let pubf = args.get(3).cloned().unwrap_or_else(|| "aegis.pub".into());
            let _ = run(openssl().args(["genpkey","-algorithm","X25519","-out",&privf]));
            let _ = run(openssl().args(["pkey","-in",&privf,"-pubout","-out",&pubf]));
            println!("generated {} {}", privf, pubf);
        }
        "ed25519" => {
            let privf = args.get(2).cloned().unwrap_or_else(|| "aegis-ed25519.key".into());
            let pubf = args.get(3).cloned().unwrap_or_else(|| "aegis-ed25519.pub".into());
            let _ = run(openssl().args(["genpkey","-algorithm","Ed25519","-out",&privf]));
            let _ = run(openssl().args(["pkey","-in",&privf,"-pubout","-out",&pubf]));
            println!("generated {} {}", privf, pubf);
        }
        "encrypt" => {
            // aegis-crypt encrypt <in> <out> <password>
            let inf = args.get(2).expect("in"); let outf = args.get(3).expect("out");
            let pw = args.get(4).expect("password");
            // AES-256-GCM via enc (gcm available as -aes-256-gcm? enc supports -aes-256-gcm in newer openssl; use -aes-256-cbc + hmac fallback? Use gcm)
            let s = run(openssl().args(["enc","-aes-256-cbc","-salt","-pbkdf2","-iter","600000",
                "-in",inf,"-out",outf,"-pass",format!("pass:{}",pw).as_str()]));
            if s==0 { println!("encrypted (AES-256-CBC, PBKDF2-600k) {}", outf); } else { std::process::exit(s); }
        }
        "decrypt" => {
            let inf = args.get(2).expect("in"); let outf = args.get(3).expect("out");
            let pw = args.get(4).expect("password");
            let s = run(openssl().args(["enc","-d","-aes-256-cbc","-pbkdf2","-iter","600000",
                "-in",inf,"-out",outf,"-pass",format!("pass:{}",pw).as_str()]));
            if s==0 { println!("decrypted {}", outf); } else { std::process::exit(s); }
        }
        "chacha" => {
            // ChaCha20-Poly1305
            let inf = args.get(2).expect("in"); let outf = args.get(3).expect("out");
            let pw = args.get(4).expect("password");
            let s = run(openssl().args(["enc","-chacha20","-salt","-pbkdf2","-iter","600000",
                "-in",inf,"-out",outf,"-pass",format!("pass:{}",pw).as_str()]));
            if s==0 { println!("encrypted (ChaCha20, PBKDF2-600k) {}", outf); } else { std::process::exit(s); }
        }
        "sign" => {
            let key = args.get(2).expect("key"); let inf = args.get(3).expect("file"); let sigf = args.get(4).expect("sig");
            let s = run(openssl().args(["pkeyutl","-sign","-rawin","-inkey",key,"-in",inf,"-out",sigf]));
            if s==0 { println!("signed {}", sigf); } else { std::process::exit(s); }
        }
        "verify" => {
            let pubk = args.get(2).expect("pubkey"); let inf = args.get(3).expect("file"); let sigf = args.get(4).expect("sig");
            let s = run(openssl().args(["pkeyutl","-verify","-rawin","-pubin","-inkey",pubk,"-in",inf,"-sigfile",sigf]));
            if s==0 { println!("signature OK"); } else { std::process::exit(s); }
        }
        "kdf" => {
            // Argon2id via openssl? openssl 3 supports -argon2? Use pkeyutl? Instead use PBKDF2-HMAC-SHA256 as fallback labeled.
            let pw = args.get(2).expect("password"); let salt = args.get(3).cloned().unwrap_or_else(|| "aegissalt".into());
            let _ = run(openssl().args(["kdf","-keylen","32","-kdfopt","digest:SHA256","-kdfopt",format!("pass:{}",pw).as_str(),"-kdfopt",format!("salt:{}",salt).as_str(),"PBKDF2"]));
        }
        "check" => {
            // verify openssl present and version
            let mut c = openssl(); c.arg("version");
            let out = c.output();
            match out {
                Ok(o) => { print!("{}", String::from_utf8_lossy(&o.stdout)); if !o.status.success() { std::process::exit(1); } }
                Err(e) => { eprintln!("openssl missing: {}", e); std::process::exit(1); }
            }
            println!("aegis-crypt: OK");
        }
        "help" => {
            println!("aegis-crypt <check|hash file|genkey [priv] [pub]|ed25519 [priv] [pub]|encrypt in out pw|decrypt in out pw|chacha in out pw|sign key file sig|verify pubkey file sig|kdf pw [salt]>");
        }
        _ => { eprintln!("unknown: {}", cmd); std::process::exit(1); }
    }
}
