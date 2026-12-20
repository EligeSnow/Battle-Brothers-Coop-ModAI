cmake_minimum_required(VERSION 3.26)

project(bb_coop_campaign LANGUAGES CXX)
include(CTest)

if(NOT WIN32)
  message(FATAL_ERROR "The bridge targets the 32-bit Windows Battle Brothers executable.")
endif()

add_executable(bb-coop-compat-check src/main.cpp)
target_compile_features(bb-coop-compat-check PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-compat-check PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_link_libraries(bb-coop-compat-check PRIVATE bcrypt version)

add_library(bb-coop-bridge SHARED
  src/bridge/bridge.cpp
  src/bridge/bridge.def
  src/protocol/coop_protocol.cpp
  src/transport/coop_transport.cpp
  src/session/coop_host.cpp
  src/session/network_session.cpp
)
target_compile_features(bb-coop-bridge PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-bridge PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
option(BBCOOP_SCOPED_LOOPBACK_QA "Include encounter fixture driver for isolated split-loopback QA" OFF)
if (BBCOOP_SCOPED_LOOPBACK_QA)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_SCOPED_LOOPBACK_QA)
endif()
option(BBCOOP_APPLICATION_LANE "Include the live co-op application transport facade" OFF)
option(BBCOOP_APPLICATION_LANE_QA "Include explicit native entry points for isolated application-lane QA" OFF)
if(BBCOOP_APPLICATION_LANE AND BBCOOP_APPLICATION_LANE_QA)
  message(FATAL_ERROR "The live application facade and isolated QA surface are mutually exclusive")
elseif(BBCOOP_APPLICATION_LANE)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_APPLICATION_LANE)
elseif(BBCOOP_APPLICATION_LANE_QA)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_APPLICATION_LANE_QA)
endif()
option(BBCOOP_SOLO_WITNESS_PILOT "Include the local host-only combat result witness prototype" OFF)
if(BBCOOP_SOLO_WITNESS_PILOT)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_SOLO_WITNESS_PILOT)
endif()
target_link_libraries(bb-coop-bridge PRIVATE bcrypt ws2_32 iphlpapi)
set_target_properties(bb-coop-bridge PROPERTIES OUTPUT_NAME "bb-coop-bridge")
if(MSVC)
  # This DLL runs inside the pinned game, whose local 2015 MSVC DLLs
  # predate the current mutex layout. Do not bind the bridge to those DLLs.
  set_property(TARGET bb-coop-bridge PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
endif()

add_executable(bb-coop-protocol-test
  src/protocol/coop_protocol.cpp
  src/protocol/protocol_test.cpp
)
target_compile_features(bb-coop-protocol-test PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-protocol-test PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-protocol-test PRIVATE src/protocol)

add_executable(bb-coop-transport-test
  src/protocol/coop_protocol.cpp
  src/transport/coop_transport.cpp
  src/transport/transport_test.cpp
)
target_compile_features(bb-coop-transport-test PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-transport-test PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-transport-test PRIVATE src/protocol src/transport)
target_link_libraries(bb-coop-transport-test PRIVATE ws2_32 iphlpapi)

add_executable(bb-coop-host-test
  src/protocol/coop_protocol.cpp
  src/transport/coop_transport.cpp
  src/session/coop_host.cpp
  src/session/host_test.cpp
)
target_compile_features(bb-coop-host-test PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-host-test PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-host-test PRIVATE src/protocol src/transport src/session)
target_link_libraries(bb-coop-host-test PRIVATE ws2_32 iphlpapi)

add_executable(bb-coop-network-test
  src/protocol/coop_protocol.cpp
  src/transport/coop_transport.cpp
  src/session/coop_host.cpp
  src/session/network_session.cpp
  src/session/network_test.cpp
)
target_compile_features(bb-coop-network-test PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-network-test PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-network-test PRIVATE src/protocol src/transport src/session)
target_link_libraries(bb-coop-network-test PRIVATE bcrypt ws2_32 iphlpapi)
option(BBCOOP_PLAYER_ESCAPE_PILOT "Accept reviewed tactical Break Free intents in isolated pilot only" OFF)
if(BBCOOP_PLAYER_ESCAPE_PILOT)
  target_compile_definitions(bb-coop-network-test PRIVATE BBCOOP_PLAYER_ESCAPE_PILOT)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_PLAYER_ESCAPE_PILOT)
endif()

option(BBCOOP_GUEST_FOOTWORK_PILOT "Test scoped guest Footwork on isolated roles only" OFF)
if(BBCOOP_GUEST_FOOTWORK_PILOT)
  target_compile_definitions(bb-coop-network-test PRIVATE BBCOOP_GUEST_FOOTWORK_PILOT)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_GUEST_FOOTWORK_PILOT)
endif()

option(BBCOOP_GUEST_STOCK_ABILITY_PILOT "Allow opt-in guest stock direct attacks and Adrenaline in isolated QA" OFF)
if(BBCOOP_GUEST_STOCK_ABILITY_PILOT)
  target_compile_definitions(bb-coop-network-test PRIVATE BBCOOP_GUEST_STOCK_ABILITY_PILOT)
  target_compile_definitions(bb-coop-bridge PRIVATE BBCOOP_GUEST_STOCK_ABILITY_PILOT)
endif()


add_executable(bb-coop-launcher src/launcher/main.cpp)
target_compile_features(bb-coop-launcher PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-launcher PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_link_libraries(bb-coop-launcher PRIVATE bcrypt version ole32 uuid)


add_executable(bb-coop-desktop-check src/tools/desktop_check.cpp)
target_compile_features(bb-coop-desktop-check PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-desktop-check PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_link_libraries(bb-coop-desktop-check PRIVATE ole32 uuid)

if(MSVC)
  target_compile_options(bb-coop-compat-check PRIVATE /W4 /permissive- /utf-8)
  target_compile_options(bb-coop-bridge PRIVATE /W4 /permissive- /utf-8)
  # Players can build the same Release bridge in different folders without
  # differing fingerprints caused only by timestamps or link metadata.
  target_compile_options(bb-coop-bridge PRIVATE $<$<CONFIG:Release>:/Brepro>)
  target_link_options(bb-coop-bridge PRIVATE $<$<CONFIG:Release>:/Brepro> $<$<CONFIG:Release>:/INCREMENTAL:NO>)
  target_compile_options(bb-coop-transport-test PRIVATE /W4 /permissive- /utf-8)
  target_compile_options(bb-coop-host-test PRIVATE /W4 /permissive- /utf-8)
  target_compile_options(bb-coop-network-test PRIVATE /W4 /permissive- /utf-8)
endif()


# Isolated authenticated loopback proof using one already-generated QA save.
add_executable(bb-coop-bootstrap-wire-qa
  src/tools/bootstrap_loopback_qa.cpp
  src/protocol/coop_protocol.cpp
  src/transport/coop_transport.cpp
  src/session/coop_host.cpp
  src/session/network_session.cpp
)
target_compile_features(bb-coop-bootstrap-wire-qa PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-bootstrap-wire-qa PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-bootstrap-wire-qa PRIVATE src/protocol src/transport src/session)
target_link_libraries(bb-coop-bootstrap-wire-qa PRIVATE bcrypt ws2_32 iphlpapi)
if(MSVC)
  target_compile_options(bb-coop-bootstrap-wire-qa PRIVATE /W4 /permissive- /utf-8)
endif()

# Production campaign transfer and route validation. The first target
# excludes raw-path and loopback entry points at compile time. The second
# never creates a socket or transfers any campaign data.
set(BBCOOP_LAN_COMPONENTS src/protocol/coop_protocol.cpp src/transport/coop_transport.cpp
    src/session/coop_host.cpp src/session/network_session.cpp)
add_executable(bb-coop-campaign-transfer src/tools/bootstrap_loopback_qa.cpp ${BBCOOP_LAN_COMPONENTS})
add_executable(bb-coop-lan-route src/tools/coop_lan_route.cpp ${BBCOOP_LAN_COMPONENTS})
foreach(target bb-coop-campaign-transfer bb-coop-lan-route)
  target_compile_features(${target} PRIVATE cxx_std_20)
  target_compile_definitions(${target} PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
  target_include_directories(${target} PRIVATE src/protocol src/transport src/session)
  target_link_libraries(${target} PRIVATE bcrypt ws2_32 iphlpapi)
  if(MSVC)
    target_compile_options(${target} PRIVATE /W4 /permissive- /utf-8 /Brepro)
    target_link_options(${target} PRIVATE /Brepro)
  endif()
endforeach()
target_compile_definitions(bb-coop-campaign-transfer PRIVATE BBCOOP_CAMPAIGN_TRANSFER=1)

# QA-only offline archive adapter for a verified post-battle save pair.
add_executable(bb-coop-pair-archive-qa src/tools/pair_archive_qa.cpp src/persistence/checkpoint.cpp)
target_compile_features(bb-coop-pair-archive-qa PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-pair-archive-qa PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-pair-archive-qa PRIVATE src/persistence)
target_link_libraries(bb-coop-pair-archive-qa PRIVATE bcrypt)
if(MSVC)
  target_compile_options(bb-coop-pair-archive-qa PRIVATE /W4 /permissive- /utf-8)
endif()


# Exercised with synthetic saves; always keep the assertions enabled.
add_executable(bb-coop-recovery-test
  src/persistence/recovery_protocol_test.cpp
  src/persistence/recovery_protocol.cpp
  src/persistence/checkpoint.cpp
)
target_compile_features(bb-coop-recovery-test PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-recovery-test PRIVATE UNICODE _UNICODE NOMINMAX)
target_link_libraries(bb-coop-recovery-test PRIVATE bcrypt)
if(MSVC)
  target_compile_options(bb-coop-recovery-test PRIVATE /W4 /permissive- /utf-8)
endif()

# Fixed synthetic two-peer connectivity check. No game files or launch.
add_executable(bb-coop-peer-probe-qa
  src/tools/peer_probe_qa.cpp
  src/protocol/coop_protocol.cpp
  src/transport/coop_transport.cpp
  src/session/coop_host.cpp
  src/session/network_session.cpp
)
target_compile_features(bb-coop-peer-probe-qa PRIVATE cxx_std_20)
target_compile_definitions(bb-coop-peer-probe-qa PRIVATE UNICODE _UNICODE WIN32_LEAN_AND_MEAN NOMINMAX)
target_include_directories(bb-coop-peer-probe-qa PRIVATE src/protocol src/transport src/session)
target_link_libraries(bb-coop-peer-probe-qa PRIVATE bcrypt ws2_32 iphlpapi)
if(MSVC)
  target_compile_options(bb-coop-peer-probe-qa PRIVATE /W4 /permissive- /utf-8)
endif()

# Test programs use assert for both actions and proof checks. Release must
# exercise the same cases as Debug, rather than compiling those calls out.
add_executable(bb-coop-battle-assignments-test src/session/battle_assignments_test.cpp)
target_compile_features(bb-coop-battle-assignments-test PRIVATE cxx_std_20)

add_executable(bb-coop-arena-lineup-test src/session/arena_lineup_test.cpp)
target_compile_features(bb-coop-arena-lineup-test PRIVATE cxx_std_20)

set(BBCOOP_TEST_TARGETS
  bb-coop-arena-lineup-test
  bb-coop-battle-assignments-test
  bb-coop-protocol-test
  bb-coop-transport-test
  bb-coop-host-test
  bb-coop-network-test
  bb-coop-recovery-test
)
foreach(target IN LISTS BBCOOP_TEST_TARGETS)
  if(MSVC)
    target_compile_options(${target} PRIVATE /UNDEBUG)
  else()
    target_compile_options(${target} PRIVATE -UNDEBUG)
  endif()
  if(BUILD_TESTING)
    add_test(NAME ${target} COMMAND ${target})
    set_tests_properties(${target} PROPERTIES TIMEOUT 65)
  endif()
endforeach()
