// QA transport probe: stream an actual isolated save through an existing
// authenticated loopback session, with bounded frames and end-to-end SHA-256.
// This does not open a LAN listener, write a profile, or invoke World.load.
#include "../session/network_session.hpp"

#include <windows.h>
#include <bcrypt.h>
#include <algorithm>
#include <array>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string_view>
#include <thread>
#include <vector>

using Bytes = std::vector<std::uint8_t>;
using Digest = std::array<std::uint8_t, 32>;
using namespace bbcoop::session;
using namespace bbcoop::transport;
using namespace std::chrono_literals;

constexpr std::size_t kBlock = 4000; // room for the encrypted printable envelope
constexpr std::size_t kMaxSave = 16 * 1024 * 1024;
constexpr auto kKind = WorldDataKind::NpcEntityStream;
constexpr std::uint64_t kSeed = 20261206;

void require(bool ok, std::string_view why) {
    if (!ok) throw std::runtime_error(std::string(why));
}

Digest digest(const Bytes& data) {
    BCRYPT_ALG_HANDLE alg = nullptr;
    require(BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, nullptr, 0) >= 0,
            "SHA-256 provider");
    Digest out{};
    const auto rc = BCryptHash(alg, nullptr, 0,
        const_cast<PUCHAR>(data.data()), static_cast<ULONG>(data.size()),
        out.data(), static_cast<ULONG>(out.size()));
    BCryptCloseAlgorithmProvider(alg, 0);
    require(rc >= 0, "SHA-256 calculation");
    return out;
}

std::string toHex(std::span<const std::uint8_t> in) {
    static constexpr char digits[] = "0123456789ABCDEF";
    std::string s; s.reserve(in.size()*2);
    for (auto v : in) { s.push_back(digits[v >> 4]); s.push_back(digits[v & 15]); }
    return s;
}

int nibble(char c) {
    if (c >= '0' && c <= '9') return c-'0';
    if (c >= 'A' && c <= 'F') return c-'A'+10;
    return -1;
}

bool fromHex(std::string_view s, Bytes& out, std::size_t maxChars=kBlock*2) {
    if (s.size() % 2 != 0 || s.size() > maxChars) return false;
    Bytes tmp; tmp.reserve(s.size()/2);
    for (std::size_t i=0;i<s.size();i+=2) {
        const auto hi=nibble(s[i]), lo=nibble(s[i+1]);
        if (hi < 0 || lo < 0) return false;
        tmp.push_back(static_cast<std::uint8_t>((hi<<4)|lo));
    }
    out=std::move(tmp); return true;
}

bool number(std::string_view s, unsigned max, unsigned& result) {
    if (s.empty() || (s.size()>1 && s.front()=='0')) return false;
    unsigned n=0;
    for (const char c : s) {
        if (c<'0' || c>'9' || n>max/10) return false;
        n=n*10+static_cast<unsigned>(c-'0');
        if (n>max) return false;
    }
    result=n; return true;
}

class Assembler {
    std::size_t expected_{}, index_{};
    Bytes bytes_;
    Bytes expectedHash_;
public:
    bool manifest(std::string_view doc) {
        constexpr std::string_view prefix="BBBOOT1|20261206|1|";
        if (expected_ || !doc.starts_with(prefix)) return false;
        doc.remove_prefix(prefix.size());
        const auto bar=doc.find('|');
        unsigned size=0;
        Bytes hash;
        if (bar==std::string_view::npos ||
            !number(doc.substr(0,bar),static_cast<unsigned>(kMaxSave),size) ||
            size==0 || !fromHex(doc.substr(bar+1),hash) || hash.size()!=32) return false;
        expected_=size; expectedHash_=std::move(hash);
        bytes_.reserve(expected_);
        return true;
    }
    bool block(std::string_view frame) {
        constexpr std::string_view prefix="BBC1|1|";
        if (!expected_ || bytes_.size()==expected_ || !frame.starts_with(prefix)) return false;
        frame.remove_prefix(prefix.size());
        auto bar=frame.find('|');
        unsigned idx=0;
        Bytes part;
        if (bar==std::string_view::npos || !number(frame.substr(0,bar),
            static_cast<unsigned>(kMaxSave/kBlock)+1,idx) || idx!=index_ ||
            !fromHex(frame.substr(bar+1),part) ||
            part.size()!=std::min(kBlock,expected_-bytes_.size())) return false;
        bytes_.insert(bytes_.end(),part.begin(),part.end());
        ++index_;
        return true;
    }
    bool hasAllBytes() const { return expected_ != 0 && bytes_.size()==expected_; }
    bool complete() const {
        if (!hasAllBytes()) return false;
        const auto d=digest(bytes_);
        return std::equal(d.begin(),d.end(),expectedHash_.begin(),expectedHash_.end());
    }
    const Bytes& contents() const { return bytes_; }
};

Bytes readFixture(const std::filesystem::path& file) {
    const auto size=std::filesystem::file_size(file);
    require(size>0 && size<=kMaxSave,"source QA save outside bootstrap bounds");
    Bytes out(static_cast<std::size_t>(size));
    std::ifstream in(file,std::ios::binary);
    require(static_cast<bool>(in.read(reinterpret_cast<char*>(out.data()),
        static_cast<std::streamsize>(out.size()))),"could not read isolated QA save");
    require(in.peek()==std::char_traits<char>::eof(),"QA save changed size during read");
    return out;
}

std::string readWire(HostSession& host, GuestSession& guest, std::string doc) {
    std::string why, got;
    require(host.publishWorldData(kKind,std::move(doc),why),why);
    const auto revision=host.worldData(kKind).revision;
    const auto until=std::chrono::steady_clock::now()+5s;
    while (std::chrono::steady_clock::now()<until) {
        const auto h=host.poll(0,why);
        require(h!=PollResult::Error,why);
        const auto g=guest.poll(0,why);
        require(g!=PollResult::Error,why);
        if (got.empty()) guest.popNpcEntityStream(got);
        if (!got.empty() && host.worldDataAckedRevision(kKind)==revision) return got;
    }
    throw std::runtime_error("bootstrap frame not acknowledged");
}

class AesGcm {
    BCRYPT_ALG_HANDLE alg_{};
    BCRYPT_KEY_HANDLE key_{};
    Bytes buffer_;
    static constexpr std::size_t nonceLen=12, tagLen=16;
    static constexpr std::string_view header="ENC2|";
    static constexpr std::string_view context="BB-BOOTSTRAP-IMAGE-V2";

    void close() {
        if (key_) BCryptDestroyKey(key_);
        key_=nullptr;
        if (alg_) BCryptCloseAlgorithmProvider(alg_, 0);
        alg_=nullptr;
    }
    static void infoFor(BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO& i,
                        PUCHAR nonce, PUCHAR tag) {
        BCRYPT_INIT_AUTH_MODE_INFO(i);
        i.pbNonce=nonce; i.cbNonce=static_cast<ULONG>(nonceLen);
        i.pbTag=tag; i.cbTag=static_cast<ULONG>(tagLen);
        i.pbAuthData=reinterpret_cast<PUCHAR>(const_cast<char*>(context.data()));
        i.cbAuthData=static_cast<ULONG>(context.size());
    }

public:
    explicit AesGcm(std::string_view sessionSecret) {
        Bytes raw;
        require(sessionSecret.size()==64 && fromHex(sessionSecret,raw) && raw.size()==32,
                "invalid AES bootstrap key");
        raw.insert(raw.end(),context.begin(),context.end());
        auto keyBytes=digest(raw); // independent key derived from the ephemeral random secret
        SecureZeroMemory(raw.data(),raw.size());
        try {
            require(BCryptOpenAlgorithmProvider(&alg_,BCRYPT_AES_ALGORITHM,nullptr,0)>=0,
                    "bootstrap AES provider");
            require(BCryptSetProperty(alg_,BCRYPT_CHAINING_MODE,
                reinterpret_cast<PUCHAR>(const_cast<wchar_t*>(BCRYPT_CHAIN_MODE_GCM)),
                sizeof(BCRYPT_CHAIN_MODE_GCM),0)>=0,"bootstrap AES GCM mode");
            DWORD size=0, read=0;
            require(BCryptGetProperty(alg_,BCRYPT_OBJECT_LENGTH,reinterpret_cast<PUCHAR>(&size),
                sizeof(size),&read,0)>=0 && size>0 && read==sizeof(size),"bootstrap AES object size");
            buffer_.resize(size);
            require(BCryptGenerateSymmetricKey(alg_,&key_,buffer_.data(),
                static_cast<ULONG>(buffer_.size()),keyBytes.data(),
                static_cast<ULONG>(keyBytes.size()),0)>=0,"bootstrap AES key setup");
        } catch (...) {
            SecureZeroMemory(keyBytes.data(),keyBytes.size());
            close();
            throw;
        }
        SecureZeroMemory(keyBytes.data(),keyBytes.size());
    }
    AesGcm(const AesGcm&)=delete;
    AesGcm& operator=(const AesGcm&)=delete;
    ~AesGcm(){ close(); if(!buffer_.empty()) SecureZeroMemory(buffer_.data(),buffer_.size()); }

    std::string sealText(std::string_view plain) {
        require(!plain.empty() && header.size()+2*(plain.size()+nonceLen+tagLen)<=kMaxWorldDataBytes,
                "bootstrap GCM protected frame exceeds transport bound");
        Bytes blob(nonceLen+tagLen+plain.size());
        require(BCryptGenRandom(nullptr,blob.data(),static_cast<ULONG>(nonceLen),
                BCRYPT_USE_SYSTEM_PREFERRED_RNG)>=0,"bootstrap GCM nonce");
        BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO mode;
        infoFor(mode,blob.data(),blob.data()+nonceLen);
        ULONG written=0;
        require(BCryptEncrypt(key_,reinterpret_cast<PUCHAR>(const_cast<char*>(plain.data())),
            static_cast<ULONG>(plain.size()),&mode,nullptr,0,blob.data()+nonceLen+tagLen,
            static_cast<ULONG>(plain.size()),&written,0)>=0 && written==plain.size(),
            "bootstrap GCM encryption");
        return std::string(header)+toHex(blob);
    }

    bool openText(std::string_view wire,std::string& plain) {
        if (!wire.starts_with(header) || wire.size()>kMaxWorldDataBytes) return false;
        Bytes blob;
        if (!fromHex(wire.substr(header.size()),blob,kMaxWorldDataBytes) ||
            blob.size()<=nonceLen+tagLen) return false;
        BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO mode;
        infoFor(mode,blob.data(),blob.data()+nonceLen);
        const auto size=blob.size()-nonceLen-tagLen;
        std::string out(size,'\0');
        ULONG written=0;
        if (BCryptDecrypt(key_,blob.data()+nonceLen+tagLen,static_cast<ULONG>(size),&mode,
            nullptr,0,reinterpret_cast<PUCHAR>(out.data()),static_cast<ULONG>(size),&written,0)<0 ||
            written!=size) return false;
        plain=std::move(out);
        return true;
    }
};

std::string sessionKey() {
    std::array<char,65> value{};
    const auto len=GetEnvironmentVariableA("BBCOOP_BOOTSTRAP_KEY",value.data(),
                                           static_cast<DWORD>(value.size()));
    Bytes checked;
    require(len==64 && fromHex(std::string_view(value.data(),len), checked) &&
            checked.size()==32,"missing or invalid ephemeral bootstrap key");
    return std::string(value.data(),len);
}

std::uint16_t requirePort(const wchar_t* text) {
    unsigned port=0;
    for (const wchar_t* c=text; *c; ++c) {
        require(*c>=L'0' && *c<=L'9' && port<=6553,"invalid bootstrap port");
        port=port*10+static_cast<unsigned>(*c-L'0');
    }
    require(port>0 && port<=65535,"invalid bootstrap port");
    return static_cast<std::uint16_t>(port);
}

void sendDocument(HostSession& host, std::string text) {
    std::string why;
    if (!host.publishWorldData(kKind,std::move(text),why)) throw std::runtime_error(why);
    const auto revision=host.worldData(kKind).revision;
    const auto until=std::chrono::steady_clock::now()+8s;
    while (std::chrono::steady_clock::now()<until) {
        if (host.poll(0,why)==PollResult::Error) throw std::runtime_error(why);
        if (host.worldDataAckedRevision(kKind)==revision) return;
        std::this_thread::yield();
    }
    throw std::runtime_error("bootstrap host delivery timeout");
}

namespace fs = std::filesystem;
fs::path privateQaRoot() {
    wchar_t file[32768]{};
    const DWORD n = GetModuleFileNameW(nullptr, file, static_cast<DWORD>(std::size(file)));
    require(n > 0 && n < std::size(file), "bootstrap executable path unavailable");
    const auto own = fs::path(file).parent_path();
    const auto root = fs::canonical(own);
    require(root == own && root.filename() == L"coop-campaign-1.5.0.15-build" &&
            root.parent_path().filename() == L"local" &&
            fs::is_regular_file(root.parent_path().parent_path() / L"win32" / L"BattleBrothers.exe"),
            "bootstrap must be run from an installed co-op build directory");
    return root;
}
constexpr wchar_t kPrivateSourceTail[] = LR"(A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_roundtrip_A.sav)";

std::string requireIpText(std::wstring_view raw) {
    require(!raw.empty() && raw.size() <= 15, "invalid explicit IPv4");
    std::string out;
    for (const auto c : raw) {
        require((c >= L'0' && c <= L'9') || c == L'.', "explicit IPv4 must be numeric");
        out.push_back(static_cast<char>(c));
    }
    return out;
}

void validatePrivatePair(std::string_view local, std::string_view remote) {
    require(bbcoop::transport::isPrivateCoopPair(local, remote),
            "private bootstrap requires two concrete private IPv4 addresses");
    require(local != remote, "private bootstrap interfaces must be distinct");
}

std::filesystem::path approvedPrivateSource(const std::filesystem::path& run) {
    const auto exact = fs::canonical(run);
    const auto root = fs::canonical(privateQaRoot() / "qa-runs");
    require(exact.parent_path() == root && fs::is_regular_file(exact / "manifest.json"),
            "private bootstrap source must be a directly verified isolated QA run");
    const auto source = exact / kPrivateSourceTail;
    require(fs::canonical(source) == source && fs::is_regular_file(source),
            "private bootstrap source save cannot redirect outside its test run");
    return source;
}

std::filesystem::path approvedPrivateDestination(const std::filesystem::path& stage) {
    const auto exact = fs::canonical(stage);
    const auto root = privateQaRoot();
    require(exact.parent_path() == root && exact.filename().wstring().starts_with(L"bootstrap-transfer-") &&
            fs::is_directory(exact), "private bootstrap destination must be a fresh isolated staging folder");
    require(!fs::exists(exact / "received-host.sav"),
            "private bootstrap will not replace any existing staged save");
    return exact / "received-host.sav";
}

void hostProcess(const std::filesystem::path& source, std::uint16_t port = 0,
                 std::string_view bindIPv4 = {}, std::string_view peerIPv4 = {}, bool privateMode = false) {
    const auto data=readFixture(source);
    const auto hash=toHex(digest(data));
    HostSession host;
    std::string why;
    const auto secret=sessionKey();
    AesGcm channel(secret);
    const auto check=channel.sealText("campaign bootstrap");
    std::string proof;
    require(channel.openText(check,proof) && proof=="campaign bootstrap","local GCM roundtrip");
    auto changed=check;
    changed.back()=changed.back()=='0' ? '1' : '0';
    require(!channel.openText(changed,proof),"changed GCM document accepted");
    if (!host.open(port,kSeed,secret,privateMode,why,bindIPv4,peerIPv4))
        throw std::runtime_error(why);
    std::cout << "BOOTSTRAP_READY port=" << host.port() << '\n' << std::flush;
    const auto until=std::chrono::steady_clock::now()+(privateMode ? 90s : 25s);
    while (!host.clientJoined() && std::chrono::steady_clock::now()<until) {
        if (host.poll(100,why)==PollResult::Error) throw std::runtime_error(why);
    }
    require(host.clientJoined(),"bootstrap host timed out waiting for authenticated guest");
    sendDocument(host,channel.sealText("BBBOOT1|20261206|1|"+std::to_string(data.size())+"|"+hash));
    std::size_t n=0;
    for (std::size_t off=0;off<data.size();off+=kBlock) {
        const auto part=std::span<const std::uint8_t>(data).subspan(off,
            std::min(kBlock,data.size()-off));
        sendDocument(host,channel.sealText("BBC1|1|"+std::to_string(n)+"|"+toHex(part)));
        ++n;
    }
    std::cout << "BOOTSTRAP_DELIVERED bytes=" << data.size() << " frames=" << n
              << " SHA256=" << hash << '\n';
}

void stageReceived(const std::filesystem::path& requested, const Bytes& bytes) {
    const auto safeRoot=privateQaRoot();
    const auto parent=std::filesystem::canonical(requested.parent_path());
    require(parent.parent_path()==safeRoot &&
            parent.filename().wstring().starts_with(L"bootstrap-transfer-") &&
            requested.filename()==L"received-host.sav","invalid isolated bootstrap staging destination");
    const auto file=parent/L"received-host.sav";
    const auto temp=parent/L"received-host.sav.partial";
    require(!std::filesystem::exists(file)&&!std::filesystem::exists(temp),
            "bootstrap guest staging path already exists");
    HANDLE h=CreateFileW(temp.c_str(),GENERIC_WRITE,0,nullptr,CREATE_NEW,
                         FILE_ATTRIBUTE_NORMAL,nullptr);
    require(h!=INVALID_HANDLE_VALUE,"bootstrap stage file creation failed");
    DWORD written=0;
    const bool ok=WriteFile(h,bytes.data(),static_cast<DWORD>(bytes.size()),&written,nullptr) &&
        written==bytes.size() && FlushFileBuffers(h);
    CloseHandle(h);
    require(ok,"bootstrap stage data write failed");
    require(MoveFileExW(temp.c_str(),file.c_str(),MOVEFILE_WRITE_THROUGH)!=0,
            "bootstrap atomic publication failed");
}

void guestProcess(std::uint16_t port, const std::filesystem::path& destination,
                  std::string_view bindIPv4 = {}, std::string_view hostIPv4 = "127.0.0.1") {
    GuestSession guest;
    std::string why;
    const auto secret=sessionKey();
    AesGcm channel(secret);
    if (!guest.open(0,hostIPv4,port,kSeed,secret,why,bindIPv4))
        throw std::runtime_error(why);
    const auto until=std::chrono::steady_clock::now()+(bbcoop::transport::isPrivateCoopPair(bindIPv4,hostIPv4) ? 240s : 60s);
    Assembler receiver;
    bool started=false;
    auto retryAt=std::chrono::steady_clock::now()+250ms;
    while (std::chrono::steady_clock::now()<until) {
        if (guest.poll(5,why)==PollResult::Error) {
            // The lobby hands control to two processes. On Windows, an early UDP
            // Hello can receive an ICMP port-unreachable before the host binds.
            // Ignore only that error before authentication, not during transfer.
            if (guest.joined() || why!="recvfrom failed (WSA 10054)")
                throw std::runtime_error(why);
        }
        if (!guest.joined() && std::chrono::steady_clock::now()>=retryAt) {
            if (!guest.retryJoin(why) && why!="sendto failed (WSA 10054)")
                throw std::runtime_error(why);
            retryAt=std::chrono::steady_clock::now()+250ms;
        }
        std::string doc;
        while (guest.popNpcEntityStream(doc)) {
            std::string plain;
            require(channel.openText(doc,plain),"bootstrap protected frame authentication failed");
            if (!started) { require(receiver.manifest(plain),"invalid authenticated bootstrap manifest"); started=true; }
            else require(receiver.block(plain),"invalid authenticated bootstrap block");
            if (receiver.hasAllBytes()) {
                require(receiver.complete(),"bootstrap SHA-256 verification failed");
                stageReceived(destination,receiver.contents());
                // Keep the receiver alive briefly after saving the verified image.
                // A private link can lose the last ACK, and the sender will
                // retransmit the completed revision. GuestSession re-ACKs it.
                const auto graceEnd=std::chrono::steady_clock::now()+1500ms;
                while (std::chrono::steady_clock::now()<graceEnd) {
                    // Once the file is verified, a sender closing its transfer
                    // socket is expected and cannot invalidate the saved bytes.
                    if (guest.poll(25,why)==PollResult::Error) break;
                }
                std::cout << "BOOTSTRAP_VERIFIED cipher=AES-256-GCM bytes=" << receiver.contents().size()
                          << " SHA256=" << toHex(digest(receiver.contents())) << '\n';
                return;
            }
        }
    }
    throw std::runtime_error("bootstrap guest timed out before verifying full image");
}

int wmain(int argc, wchar_t** argv) {
    try {
#if defined(BBCOOP_CAMPAIGN_TRANSFER)
        // The shipping command never accepts raw paths or loopback probes.
        if (argc==6) {
            const std::wstring_view mode=argv[1];
            if (mode==L"--host" || mode==L"--join") {
                const auto local=requireIpText(argv[2]), peer=requireIpText(argv[3]);
                validatePrivatePair(local,peer);
                const auto port=requirePort(argv[4]);
                require(port!=0,"use a concrete LAN game port");
                if(mode==L"--host") hostProcess(approvedPrivateSource(argv[5]),port,local,peer,true);
                else guestProcess(port,approvedPrivateDestination(argv[5]),local,peer);
                return 0;
            }
        }
        throw std::runtime_error("usage: campaign-transfer (--host|--join) local-ip peer-ip port approved-session");
#else
        if (argc==3 && std::wstring_view(argv[1])==L"--host") { hostProcess(argv[2]); return 0; }
        if (argc==4 && std::wstring_view(argv[1])==L"--guest") { guestProcess(requirePort(argv[2]),argv[3]); return 0; }
        if (argc==6 && std::wstring_view(argv[1])==L"--host-private-qa") {
            const auto local=requireIpText(argv[2]), peer=requireIpText(argv[3]);
            validatePrivatePair(local,peer);
            hostProcess(approvedPrivateSource(argv[5]),requirePort(argv[4]),local,peer,true);
            return 0;
        }
        if (argc==6 && std::wstring_view(argv[1])==L"--guest-private-qa") {
            const auto local=requireIpText(argv[2]), peer=requireIpText(argv[3]);
            validatePrivatePair(local,peer);
            guestProcess(requirePort(argv[4]),approvedPrivateDestination(argv[5]),local,peer);
            return 0;
        }
        if ((argc==5 || argc==6) && std::wstring_view(argv[1])==L"--host-split-loopback-qa") {
            const auto local=requireIpText(argv[2]), peer=requireIpText(argv[3]);
            require(local!=peer && bbcoop::transport::isCoopBindAllowed(local,false) &&
                    bbcoop::transport::isCoopBindAllowed(peer,false),
                    "split QA host requires two loopback addresses");
            hostProcess(approvedPrivateSource(argv[4]),argc==6 ? requirePort(argv[5]) : 0,local,peer,false);
            return 0;
        }
        if (argc==6 && std::wstring_view(argv[1])==L"--guest-split-loopback-qa") {
            const auto local=requireIpText(argv[2]), peer=requireIpText(argv[3]);
            require(local!=peer && bbcoop::transport::isCoopBindAllowed(local,false) &&
                    bbcoop::transport::isCoopBindAllowed(peer,false),
                    "split QA guest requires two loopback addresses");
            guestProcess(requirePort(argv[4]),approvedPrivateDestination(argv[5]),local,peer);
            return 0;
        }
        require(argc==2,"pass the disposable QA host save path");
        const auto data=readFixture(argv[1]);
        const auto hash=digest(data);
        const auto hex=toHex(hash);
        const auto header="BBBOOT1|20261206|1|"+std::to_string(data.size())+"|"+hex;
        Assembler receiver;
        require(!receiver.manifest("BBBOOT1|20261206|1|16777217|00"),"size validation failed");
        require(!receiver.block("BBC1|1|0|00"),"block accepted before manifest");

        HostSession host;
        GuestSession guest;
        std::string why;
        std::array<std::uint8_t,32> secret{};
        require(BCryptGenRandom(nullptr,secret.data(),static_cast<ULONG>(secret.size()),
            BCRYPT_USE_SYSTEM_PREFERRED_RNG)>=0,"session secret generation");
        const auto key=toHex(secret);
        require(host.open(0,kSeed,key,false,why),why);
        require(guest.open(0,"127.0.0.1",host.port(),kSeed,key,why),why);
        require(host.poll(1000,why)==PollResult::Handled,why);
        require(guest.poll(1000,why)==PollResult::Handled && guest.joined(),why);
        require(receiver.manifest(readWire(host,guest,header)),"invalid authenticated manifest");
        require(!receiver.complete(),"incomplete image accepted");

        std::size_t frames=0;
        for (std::size_t offset=0;offset<data.size();offset+=kBlock) {
            const auto part=std::span<const std::uint8_t>(data).subspan(offset,
                std::min(kBlock,data.size()-offset));
            const auto wire="BBC1|1|"+std::to_string(frames)+"|"+toHex(part);
            require(wire.size()<=kMaxWorldDataBytes,"bootstrap block exceeds transport bound");
            const auto received=readWire(host,guest,wire);
            require(receiver.block(received),"out-of-order, malformed or wrong transfer block");
            if (frames==0) require(!receiver.block(received),"duplicate image block applied");
            ++frames;
        }
        require(receiver.complete() && receiver.contents()==data,
                "received image does not match the host SHA-256 or bytes");
        Assembler negative;
        Bytes tiny{0,1,2};
        require(negative.manifest("BBBOOT1|20261206|1|3|"+toHex(digest(tiny))),
                "negative fixture manifest");
        require(negative.block("BBC1|1|0|000102"),"negative fixture block");
        require(negative.complete(),"independent digest fixture");
        Assembler corrupt;
        require(corrupt.manifest("BBBOOT1|20261206|1|3|"+toHex(digest(tiny))),
                "corrupt fixture manifest");
        require(corrupt.block("BBC1|1|0|000103") && !corrupt.complete(),
                "changed image passed digest check");
        std::cout << "Bootstrap QA: " << data.size() << " bytes via " << frames
                  << " authenticated loopback documents; SHA-256 " << hex
                  << "; bounded duplicate and corruption checks passed\n";
        return 0;
#endif
    } catch (const std::exception& e) {
#if defined(BBCOOP_CAMPAIGN_TRANSFER)
        std::cerr << "Campaign transfer failed: " << e.what() << '\n';
#else
        std::cerr << "Bootstrap QA failed: " << e.what() << '\n';
#endif
        return 1;
    }
}
