# Tiku Drivers
# Authors: Ambuj Varshney <ambuj@tiku-os.org>
# build.mk - S31 Wi-Fi and BLE in the standard build (main.c).
# SPDX-License-Identifier: Apache-2.0
#
# TIKU_DRV_WIFI_ESP_ENABLE=1 compiles the station, the access point (WPA2 and
# WPA3-SAE) and the encrypted saved profile; S31_WIFI_COUNTRY names the
# regulatory country (01, the world domain, by default).
# TIKU_DRV_BLE_ESP_ENABLE=1 adds the BLE controller (ble.mk) and needs Wi-Fi;
# S31_RADIO_COEX=1 adds the arbiter that lets both run at once.
# S31_PROFILE= builds take their radios from arch/esp32s31/port.mk instead.
ifeq ($(TIKU_PLATFORM),esp32s31)
ifeq ($(S31_RADIO_COEX),1)
ifneq ($(TIKU_DRV_BLE_ESP_ENABLE),1)
$(error S31_RADIO_COEX=1, the Wi-Fi and BLE arbiter, requires TIKU_DRV_BLE_ESP_ENABLE=1)
endif
endif
ifneq ($(filter 1,$(TIKU_DRV_WIFI_ESP_ENABLE) $(TIKU_DRV_BLE_ESP_ENABLE)),)
ifneq ($(TIKU_DRV_WIFI_ESP_ENABLE),1)
$(error On the ESP32-S31, TIKU_DRV_BLE_ESP_ENABLE=1 also needs TIKU_DRV_WIFI_ESP_ENABLE=1)
endif
S31_RADIO_DIR := drivers/wifi/esp/s31
S31_RADIO_HASH_OK := $(shell cd $(S31_RADIO_DIR) && \
    { if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS; \
      else shasum -a 256 -c SHA256SUMS; fi; } >/dev/null 2>&1 && echo yes)
ifneq ($(S31_RADIO_HASH_OK),yes)
$(error S31 radio assets missing or invalid: run python3 $(S31_RADIO_DIR)/fetch.py)
endif
include drivers/wifi/esp/sae/sources.mk
S31_SAE_HASH_OK := $(shell cd $(ESP_SAE_DIR) && \
    { if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS; \
      else shasum -a 256 -c SHA256SUMS; fi; } >/dev/null 2>&1 && echo yes)
ifneq ($(S31_SAE_HASH_OK),yes)
$(error SAE sources missing or invalid: run python3 $(ESP_SAE_DIR)/fetch.py)
endif
S31_WIFI_COUNTRY ?= 01
CFLAGS += -DTIKU_DRV_WIFI_ESP_ENABLE=1 -DTIKU_S31_WIFI_ENABLE=1 \
    -DTIKU_S31_WIFI_COUNTRY='"$(S31_WIFI_COUNTRY)"' -DTIKU_ESP_PROFILE_ENABLE=1 \
    -DTIKU_WIRELESS_AP_ENABLE=1 -DTIKU_ESP_SAE_ENABLE=1
SRCS += $(addprefix drivers/wifi/esp/,esp_core.c esp_osi.c esp_heap.c esp_glue.c \
    esp_crypto.c esp_wpa.c esp_ap.c esp_sae.c tiku_drv_wifi_esp.c)
SRCS += $(addprefix $(S31_RADIO_DIR)/,wifi_s31_arch.c phy_s31.c wifi_s31_phy.c \
    wifi_s31_profile.c radio_memory.c)
SRCS += $(addprefix tikukits/crypto/,sha1/tiku_kits_crypto_sha1.c \
    hmac/tiku_kits_crypto_hmac_sha1.c pbkdf2/tiku_kits_crypto_pbkdf2.c \
    pbkdf2/tiku_kits_crypto_pbkdf2_sha256.c aes128/tiku_kits_crypto_aes128.c \
    aeskw/tiku_kits_crypto_aeskw.c sha256/tiku_kits_crypto_sha256.c \
    ccm/tiku_kits_crypto_ccm.c gcm/tiku_kits_crypto_gcm.c)
SRCS += $(ESP_SAE_SRCS)
$(addprefix $(BUILD_DIR)/,$(ESP_SAE_SRCS:.c=.o)): CFLAGS += $(ESP_SAE_FLAGS) -Wno-unused-parameter
# The Makefile's S31 link names the ROM's own functions (.ld, .version.ld,
# .api.ld); these name the radio libraries' ROM code.
LDFLAGS += $(addprefix -T$(S31_RADIO_DIR)/vendor/esp32s31.rom,.phy.ld .pp.ld .net80211.ld .coexist.ld)
LDLIBS += -Wl,--start-group $(addprefix $(S31_RADIO_DIR)/vendor/,libnet80211.a libpp.a libcore.a \
    libphy.a) -lm -lc -lgcc -Wl,--end-group
ifeq ($(TIKU_DRV_BLE_ESP_ENABLE),1)
include $(S31_RADIO_DIR)/ble.mk
endif
endif
endif
