// Local interface validation for managed LAN / Radmin launch. No packets.
#include "../transport/coop_transport.hpp"
#include <iostream>
#include <string>
#include <string_view>

static std::string ipv4(std::wstring_view input) {
    if(input.size()<7 || input.size()>15) return {};
    std::string out;
    for(const auto ch:input) {
        if(ch!=L'.' && (ch<L'0' || ch>L'9')) return {};
        out.push_back(static_cast<char>(ch));
    }
    return out;
}

int wmain(int argc, wchar_t** argv) {
    if(argc==3) {
        const auto local=ipv4(argv[1]), peer=ipv4(argv[2]);
        if(!local.empty() && !peer.empty() && local!=peer &&
            bbcoop::transport::isPrivateCoopPair(local,peer)) {
            std::cout << "BB_COOP_LAN_ROUTE=PASS no packets sent\n";
            return 0;
        }
    }
    std::cerr << "This route is not an allowed private LAN pair.\n";
    return 1;
}
