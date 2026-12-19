Name:       harbour-weather8020
Summary:    Weather for keypad Sailfish phones (Commodore Callback 8020)
Version:    0.1.2
Release:    1
License:    MIT
BuildArch:  noarch
URL:        https://github.com/TECH4NEWBS-STORE/weather8020
Source0:    %{name}-%{version}.tar.gz
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   libsailfishapp-launcher
Requires:   pyotherside-qml-plugin-python3-qt5

# Keep the package readable by Sailfish's older rpm.
%define _binary_payload w9.gzdio
%define _source_payload w9.gzdio
%define _build_id_links none
%global debug_package %{nil}
%global __brp_mangle_shebangs %{nil}
%global __python %{nil}
%global __os_install_post %{nil}

%description
Weather8020 shows current weather, hourly and 10-day forecasts, air quality,
wind and official weather warnings (MeteoAlarm / US NWS). Built for the
Commodore Callback 8020: 480x640 portrait screen and D-pad navigation.
Data from Open-Meteo.com, no account or API key needed.

%prep
%setup -q

%build

%install
mkdir -p %{buildroot}%{_datadir}/%{name}
cp -r qml python %{buildroot}%{_datadir}/%{name}/
install -D -m 644 %{name}.desktop %{buildroot}%{_datadir}/applications/%{name}.desktop
for s in 86 108 128 172 256; do
  install -D -m 644 icons/$s.png %{buildroot}%{_datadir}/icons/hicolor/${s}x${s}/apps/%{name}.png
done

%files
%defattr(-,root,root,-)
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%changelog
* Sat Dec 19 2026 Weather8020 - 0.1.2-1
- Shorter name on the phone: "Weather" in the launcher, on the cover and in the app

* Thu Dec 17 2026 Weather8020 - 0.1.1-1
- Fix saved places and the shown place being forgotten when the app restarts
- Saves are flushed to disk at once and also kept as a backup copy in dconf
* Wed Dec 16 2026 Weather8020 - 0.1.0-1
- First test build for the Commodore Callback 8020
