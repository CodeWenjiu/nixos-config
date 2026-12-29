{ pkgs, ... }:
{
  # logind grants access to the active local session in 73-seat-late.rules.
  # services.udev.extraRules would run too late (99-local.rules).
  services.udev.packages = [
    (pkgs.writeTextDir "etc/udev/rules.d/69-embedded.rules" ''
      # CMSIS-DAP v1 also communicates through a hidraw node.
      SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0d28", ATTRS{idProduct}=="0204|0209", TAG+="uaccess"

      SUBSYSTEM!="usb", GOTO="embedded_end"
      ENV{DEVTYPE}!="usb_device", GOTO="embedded_end"

      # Use lsusb in both application and bootloader mode. Separate product IDs with |.
      # Digilent JTAG, FTDI debug probes and USB-UART bridges
      ATTR{idVendor}=="0403", ATTR{idProduct}=="6001|6010|6014", TAG+="uaccess"
      # Espressif USB JTAG/serial, CP210x, CH340 and PL2303
      ATTR{idVendor}=="303a", ATTR{idProduct}=="1001", TAG+="uaccess"
      ATTR{idVendor}=="10c4", ATTR{idProduct}=="ea60", TAG+="uaccess"
      ATTR{idVendor}=="1a86", ATTR{idProduct}=="7523", TAG+="uaccess"
      ATTR{idVendor}=="067b", ATTR{idProduct}=="2303", TAG+="uaccess"

      # Raspberry Pi Pico, Debug Probe and RP2040/RP2350 BOOTSEL
      ATTR{idVendor}=="2e8a", ATTR{idProduct}=="0003|0004|0009|000a|000c|000f", TAG+="uaccess"
      # SEGGER J-Link, CMSIS-DAP, ST-Link and STM32 DFU
      ATTR{idVendor}=="1366", ATTR{idProduct}=="0101|0105|1015|1051", TAG+="uaccess"
      ATTR{idVendor}=="0d28", ATTR{idProduct}=="0204|0209", TAG+="uaccess"
      ATTR{idVendor}=="0483", ATTR{idProduct}=="3748|374b|374e|374f|3752|df11", TAG+="uaccess"
      # Atmel/Microchip, Black Magic Probe and Olimex
      ATTR{idVendor}=="03eb", ATTR{idProduct}=="2111|2140", TAG+="uaccess"
      ATTR{idVendor}=="1d50", ATTR{idProduct}=="6018", TAG+="uaccess"
      ATTR{idVendor}=="15ba", ATTR{idProduct}=="002a|002b", TAG+="uaccess"

      LABEL="embedded_end"
    '')
  ];
}
