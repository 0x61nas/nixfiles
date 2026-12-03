{ config
, lib
, pkgs
, pkgs-unstable
, nur
, ...
}:
{
  gamingHost = false;
  imports = [
    # Include the results of the hardware scan.
    ./kurisu-hardware-configuration.nix
  ];
  # nix-secrets activates in stage 1, so the age identity under /home must be
  # mounted before the initrd activation script runs.
  fileSystems."/home".neededForBoot = true;

  # Use the shared nix-secrets module on this host.
  nix-secrets = {
    enable = true;
    identityPaths = [ "/home/anas/.nix-secrets/keys.txt" ];
    recipientAliases.anas = "age15mdtap3g9c47ahnlsse0vykncwjyfspsuvyd9m87nedq9g2azv2ssys4mh"; # public key
  };

  # OpenVPN HTTP proxy. Enable this once the Kurisu-specific secrets above
  # exist in secrets/openvpn/kurisu/.
  ovpn-proxy = {
    enable = true;
    externalInterface = "enp44s0";
    configSecret = "openvpn/kurisu/config";
    usernameSecret = "openvpn/kurisu/username";
    passwordSecret = "openvpn/kurisu/password";
    credentialsTemplate = "openvpn/kurisu/credentials";

    # MagicDNS resolves the bare name `kurisu` to this Tailscale address.
    extraLoopbackIPs = [ "100.98.50.57" ];
  };

  # Java I2P router container. Create the encrypted secrets below, then enable
  # a site to publish it.
  i2p-router = {
    enable = true;
    externalInterface = "enp44s0";
    # NixOS maps the host name to 127.0.0.2 locally; MagicDNS maps it to the
    # Tailscale address on the other hosts.
    extraLoopbackIPs = [ "127.0.0.2" "100.98.50.57" ];
    console.passwordSecret = "i2p/kurisu/console/password";
    console.universalTheming = true;
    console.embedApps = true;
    i2cp.auth = true;
    share = 65;
    bandwidth = {
      inbound = 270;
      outbound = 54;
      inboundBurst = 300;
      outboundBurst = 60;
      inboundBurstPeak = 5996;
      outboundBurstPeak = 1191;
    };
    webapps = {
      addressbook = true;
      i2psnark = true;
      i2ptunnel = true;
      imagegen = true;
      jsonrpc = true;
      susidns = true;
      susimail = true;
    };
    sites.blog = {
      enable = false;
      port = 8080;
      keySecret = "i2p/kurisu/sites/blog/keys";
    };
  };

  # Tor container. Create the onion key secret below, then enable the router
  # and the site to publish it.
  tor-router = {
    enable = false;
    externalInterface = "enp44s0";
    # NixOS maps the host name to 127.0.0.2 locally; MagicDNS maps it to the
    # Tailscale address on the other hosts.
    extraLoopbackIPs = [ "127.0.0.2" "100.98.50.57" ];
    sites.blog = {
      enable = false;
      port = 8080;
      targetPort = 8080;
      keySecret = "tor/kurisu/sites/blog/keys";
    };
  };

  # Multi-Scrobbler a playing tracker
  multi-scrobbler = {
    enable = true;
    package = nur.packages.${pkgs-unstable.stdenv.hostPlatform.system}.multi-scrobbler;
    port = 9078;
    timeZone = "Africa/Cairo";
    baseUrl = "http://kurisu:9078";
    hostConfigDir = "/var/lib/multi-scrobbler/config";
    uid = 1000;
    gid = 1001;
    adminSetupPasswordSecret = "multi-scrobbler/kurisu/admin-setup-password";
    jellyfin = {
      url = "http://mayuri:8096";
      user = "anas";
      id = "Mayuri-Jellyfin";
      apiKeySecret = "multi-scrobbler/kurisu/jellyfin-apikey";
    };
    tealFm = {
      id = "TealFm";
      identifier = "anelgarhy.bsky.social";
      appPasswordSecret = "multi-scrobbler/kurisu/teal-fm-app-password";
    };
  };


  # Networking
  networking.hostName = "Kurisu";
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager = {
    enable = true;
    dns = "systemd-resolved";
  };

  # The systemd DNS resolver
  # see: resolvectl status
  services.resolved = {
    enable = true;
  };

  networking.interfaces.enp44s0.ipv4.addresses = [{
    address = "192.168.1.3";
    prefixLength = 24;
  }];

  networking.defaultGateway = "192.168.1.1";
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  networking.firewall.enable = true;

  gpu = {
    nvidia = {
      enable = false;
      isTuring = false; # https://en.wikipedia.org/wiki/Turing_(microarchitecture)#Products_using_Turing
    };
    intel.enable = true;
    amd.enable = false;
  };
  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PermitRootLogin = "yes";
      PasswordAuthentication = true; # Set to false if using SSH keys only
      X11Forwarding = true;
    };
  };

  # Tha audio server
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
    wireplumber.enable = true;
    wireplumber.configPackages = [
      (pkgs.writeTextDir "share/wireplumber/main.lua.d/51-bluez-fix.lua" ''
        bluez_monitor.properties["bluez5.enable-sbc-xq"] = true
        bluez_monitor.properties["bluez5.enable-msbc"] = true
        bluez_monitor.properties["bluez5.enable-hw-volume"] = true
        bluez_monitor.properties["bluez5.roles"] = [ "a2dp_sink" "a2dp_source" "bap_sink" "bap_source" "hfp_hf" "hfp_ag" ]
        bluez_monitor.properties["bluez5.codecs"] = [ "sbc_sbc" "sbc_xq" "sbc_msbc" "aac" "aptx" "aptx_hd" "ldac" ]
        bluez_monitor.properties["bluez5.keep-profile"] = true
      '')
    ];
  };

  # A gui/tray to manage the bluetooth
  services.blueman.enable = true;

}
