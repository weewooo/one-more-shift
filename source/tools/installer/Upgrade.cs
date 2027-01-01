using System;
using System.Collections.Generic;
using System.IO;
using System.Diagnostics;
using System.Globalization;
using System.Linq;

namespace OneMoreShift {
    internal static class Upgrade {
        // These manifests describe only the published 0.3.1 through 0.4.2 packages. They do
        // not trust a manifest from the old installation or any external input.
        static Dictionary<string,string> Package(string build, string uninstall, string game) {
            var files = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
            { @"ANLEITUNG.txt", "2E436DFC1B6FC50D56FD7CE71946E85E2A531286ACD8318786D39C7D74943FB9" },
            { @"KNOWN_ISSUES.txt", "391CAB64AF0A74D202E8D8E8154348BD84A2EE6D13C8201C82B26A82FC75598E" },
            { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
            { @"licenses\ASSET_LICENSES.md", "26EFDA64496DBB013ABB15B1CF72E4A8A7EEA6F7C4904FE1A3B3F1D7F740188B" },
            { @"licenses\credits.json", "74529C51C5A6DCA47D005E277E6FAC34CBF81AC76385F5880DB0C1DC96E5A78C" },
            { @"licenses\Godot-COPYRIGHT.txt", "6ACD88CFABBCDCA0E435CB90B2F90145E06BDD84231B63A420A9EE3585F1A07A" },
            { @"licenses\Godot-LICENSE.txt", "B0435E3B3E4E55238F05F4B306F30524A1B2E20147810D436EAA554FA6855C80" },
            { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
            };
            files.Add(@"BUILD.txt", build);
            files.Add(@"OneMoreShift-Uninstall.exe", uninstall);
            files.Add(@"OneMoreShift.exe", game);
            return files;
        }
        internal static readonly Dictionary<string,Dictionary<string,string>> Previous = new Dictionary<string,Dictionary<string,string>> {
            { "0.4.4", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "E841C396DBC8B885EDE3C602F39266C3D0758CF2B8A7B02113E7A00B789E40DE" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "A7C17D6474396142146311003F84F6F222A5A569812DF18683490AE714D109E3" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "5E89E51935D8F5731BEC793FC5A46C372CDB76F170793BA6919188C9DE292E24" },
                { @"KNOWN_ISSUES.txt", "FEB98AE0A44F19BA3CE20C27E5463D9C8A5C13EC50D9518B018C36A4BF151A3D" },
                { @"licenses\ASSET_LICENSES.md", "3F9AD641264871D944841E30BAC52E71C2CCB52C100511D76872BC89CE00A467" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "1565198419FC26D4F09310542B477B4B78F89C96BEC8E8713AF86BACEB8417EB" },
                { @"OneMoreShift-Uninstall.exe", "32BF4B10D9B5648297BF60F05A6CD100AEC45202C9BF348A5E0435888E8B6C90" },
            } },
            { "0.4.3", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "C73FE15D238DD977D566DB1ED3427CC7FABCBF59E1DFFD300F48DE19A52E1B24" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "A185C70BA1E836ABAE58AFDB295B564AC01C15220EBE078888B454E311259465" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "A413A2C2691E0950A4F48B33B0A3A14201BB2B65507ABC649FAA04C52EBBAB78" },
                { @"KNOWN_ISSUES.txt", "401D16129C939BE6E12507433661A4191EDA1271A50E89A721AC6049E84B8257" },
                { @"licenses\ASSET_LICENSES.md", "7923980C693FD84DE0FE68C2ABAFAC9648850B271765A12DF282F28A75367F62" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "1565198419FC26D4F09310542B477B4B78F89C96BEC8E8713AF86BACEB8417EB" },
                { @"OneMoreShift-Uninstall.exe", "AE8E6C0042F1F06A302C649721F8B4C56B361EF618ED24587FC96212C6D9D7A5" },
            } },
            { "0.4.2", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "1B9D2A53709EDAE78D344DAC1DBAFF1975DD65A15E178264FDFC9E5925A93AC2" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "76D31E47BABF1ACCF6F54F684BE281C9202F3D5DE71AD1FE9F280D4555A99771" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "E473BF748097B718203DA1A72AE95ADB6B7868D96CD4BAB9B7FA297F2B6710ED" },
                { @"KNOWN_ISSUES.txt", "D13AC157F790CB7B03D3347ADB3C7A60BA1A352316B1E760407C860088D7E224" },
                { @"licenses\ASSET_LICENSES.md", "7ADA02D05AC54578F629138E6F3A07C3CFFD90DB8D48CEC3935E5B293EB848B7" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "29B50B73B732680E542CA8EACB6BBF0B09A25C0DF0F187CC9F3863DF76DF3F2B" },
                { @"OneMoreShift-Uninstall.exe", "3C7BABEBD3F084E34DEDE42E3B2ADC3FD64CB77981B22962D66A2896848811EB" },
            } },
            { "0.4.1", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "BE16A6B8E4A4A580CCECFE6AA049A9DB07EB56AD51522EC96269BC960902F8F4" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "D276FDFFB926B077413DC5F3DA9B75879874209843934D85BA40C92ECC295455" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "B3EB7BBC646BCF1A217EE728FDFBFD939E465B0CBDFED01DCC9912BA44456604" },
                { @"KNOWN_ISSUES.txt", "F4E309F1F5DBE3FBA3F7199C431DFDE36427D9108CDF0DD52229440BF3E34282" },
                { @"licenses\ASSET_LICENSES.md", "9EDF2CA9E2DD806313C130B351CFC6B32F42D7BC66496AB81D095AE706428731" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "853D28EDA7E0DAC3A0D0258BAE46BB5CBF77B4AA582554005361C0420EADDC33" },
                { @"OneMoreShift-Uninstall.exe", "4582C187F88CBE85B21BC800689FE0EAB933BC0CEC43905C3A0927AC4077EEB4" },
            } },
            { "0.4.0", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "7BFDA12BF60826C7DC9688FE7851895F0FFC5C49B974B947A4FBC836987E9AB0" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "6347F125058866C480FAFC6F88EFD275346825120CD6DDEF6CB7498DA89DE9AA" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "8FC5EE829546F18F7766AA7A972D27B3820E0307DD83A9190A225BC9762E0A63" },
                { @"KNOWN_ISSUES.txt", "9A0406C4DF75242844B44F1EF14F4A492FC5F8D0BC3F2E523796DF7C71F5B10A" },
                { @"licenses\ASSET_LICENSES.md", "9AC822D5870735B69F2517DE9A819B2B52B983668395C097BB47DD3EB8145E63" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "853D28EDA7E0DAC3A0D0258BAE46BB5CBF77B4AA582554005361C0420EADDC33" },
                { @"OneMoreShift-Uninstall.exe", "F9A450C2B52620C2535869215896A096988625778C40A72A3192728E0EC4E962" },
            } },
            { "0.3.5.2", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "46B7E1F88E390C73F5E423FF0EFF59AF42A7C7A5E12B78D495B36D6179B44BA1" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "823707B6BAC8C0D9A14B6DB2B15E2EC2712F3582E19B1092770E6355BEE5C02D" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "F1CFB40C2E0FF3B9CD662D4992BA0793D8A9C9DA9B4D490FC66198B02D4872AC" },
                { @"KNOWN_ISSUES.txt", "641BA21071437015903458CDE4EF22E36258C94CB272B403890082466FCB8288" },
                { @"licenses\ASSET_LICENSES.md", "7306079629CF06CB31FD85674669E4CCB911A6107E5BB094C8165383FAAF1F9D" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "853D28EDA7E0DAC3A0D0258BAE46BB5CBF77B4AA582554005361C0420EADDC33" },
                { @"OneMoreShift-Uninstall.exe", "063D583B9C31B33ECE12B4C2E1B27AB27FF355688A2E03AE5A7287E35E2BC42B" },
            } },
            { "0.3.5.1", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "D6FF0394C9E28E23A4DF58D4CDE1BCE5A0DF02C1F6EA1923F6FF91BDCE30BAF2" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "283F19E22E1133E2C31585024CF5CDD41D60EB0AEDC00BC19630F902236D7221" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "F2F2D5B4D2453F6F0EF3164ECE424096C76560A8059FEDD12546034898D56336" },
                { @"KNOWN_ISSUES.txt", "2ED3F6F7F57EE5D7357B9DA1544CA4FD2D06E4DAD966614DAE4CC9B25E6516AF" },
                { @"licenses\ASSET_LICENSES.md", "FC8A686FB597A0A619D855F6CB29ADB52D0F2168D1EF4258DE7A383E85C7F488" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "853D28EDA7E0DAC3A0D0258BAE46BB5CBF77B4AA582554005361C0420EADDC33" },
                { @"OneMoreShift-Uninstall.exe", "ADA07D95AE9008DC570C6246F931DC1AAAE2713BF93B28E64AD8A60AE4A1381F" },
            } },
            { "0.3.5", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "8072E1E9D2FE88DF549A0610FFC2EDC62A79EFB6F69EEEFC31F1FE71A3F5C12D" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "50AA72137F56AF3B31438A2E2516AA0E3ED8E5007F52CF837B18266F81242D85" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "865D56F6D5F40E4615C236C144477E519D9F882ED9EA1EA310D56E341304748C" },
                { @"KNOWN_ISSUES.txt", "6667EAF3E9427F583975D0310AFBF4F2A18210DD2559B86AC7A2C71BA97A1A58" },
                { @"licenses\ASSET_LICENSES.md", "0A6C499FC5C16D0680A4B072F0BE8DD9FC6616F9917F645CF718B30B6611FC1D" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "853D28EDA7E0DAC3A0D0258BAE46BB5CBF77B4AA582554005361C0420EADDC33" },
                { @"OneMoreShift-Uninstall.exe", "D95A0B58F55DF3FD23ED234E76B8B3A06955A08D93006B587895C23DA83ACCF2" },
            } },
            { "0.3.4.1", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "10E70046F7959E382EE86E3D4AB6088CE818F762942542B91D8E1391C944A570" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "B899F06E2DDAE9D667A94EC55B2BB18A2E2FC011053C63C023A274B4212222A6" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "5E6BC38325B5640E88F41251688C87F78EBD291AC77722F397D27554BD8D55BA" },
                { @"KNOWN_ISSUES.txt", "DCB38BCD150D0A07132C907BE46705365CAFD74F19126C03C36BAE92DFB66D98" },
                { @"licenses\ASSET_LICENSES.md", "D8696A42C042AE6BAA0697B4FD9D9B96FB6B3BF14CE4F93938817DB6CA98E0A8" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "853D28EDA7E0DAC3A0D0258BAE46BB5CBF77B4AA582554005361C0420EADDC33" },
                { @"OneMoreShift-Uninstall.exe", "467EF102977CDD68E30149868164BBA1576AF36C1A681B93DA14CCE982575EC7" },
            } },
            { "0.3.4", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "F31F8249C3F638064B6742F4595FAC8637771EBD2ABE1C117B77153AEB674ED0" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "9490EB63925DD4712988EFCD6A992EE661624023EFAF258A506A2113FEF25C77" },
                { @"libwebrtc_native.windows.template_release.x86_64.dll", "3A8053D325A874493F596630B0F165F3A83E265C61D9FD87D82DA6CB4C2A81FD" },
                { @"licenses\LICENSE.libdatachannel", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libjuice", "CDE215E5B42363EB28CA2462C4558FF4807B38F383C537624C31E44657AC58F4" },
                { @"licenses\LICENSE.libsrtp", "56151B4ACF86106F0756D130187FB9C855D07B0378933CB245DED359DC39F682" },
                { @"licenses\LICENSE.mbedtls", "F8582E76DE1B7DD1CAA680AB9A82CF2455B4392F00613B68A63DF88121909175" },
                { @"licenses\LICENSE.plog", "B88260CD359627F608E831653DB4E23E639A6C044CB4E4BABDFF51898C7BC7E5" },
                { @"licenses\LICENSE.usrsctp", "654779A3C456296FE43D4F452A441A257F0AFB2F3A7495CDE5D35D02F08E916D" },
                { @"licenses\LICENSE.webrtc-native", "404B8C5BED5207C71762B18652F6D397667ACF9946C8D1FFBCA5DEEE77B56415" },
                { @"GUIDE.txt", "A26284A9C0D40231B28A4D7CC069B5BBDD6104C9E82EE3C33C52B996BC6928F5" },
                { @"KNOWN_ISSUES.txt", "4C9464742054A12A94A8CFA24BE9464816386C7AB672E6F5472A50F4F8FF0049" },
                { @"licenses\ASSET_LICENSES.md", "B679768037A052FCD454570013C7923BDE9AAA2B73859724A4A32BA37D774E7B" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "84C3E58B1013D3235D8AEF6AC700E6EC78EAA4ACF520EFB05929EA1F4D434024" },
                { @"OneMoreShift-Uninstall.exe", "451FAFF6DE696CB1CC906AC1FED30CB9B25DD51E9C323BF1C9F8C8007F715380" },
            } },
            { "0.3.3", new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
                { @"OneMoreShift.exe", "B4350A91FB39C775D761B2A59A0DE49E76B3672C138380A1C58C8CAF2BCF1DF9" },
                { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
                { @"BUILD.txt", "EEA69A8EFDFEE7EC56AF5F6EA924914B6FBCD6BF86A04E68F7B34FB74D85A27F" },
                { @"GUIDE.txt", "A26284A9C0D40231B28A4D7CC069B5BBDD6104C9E82EE3C33C52B996BC6928F5" },
                { @"KNOWN_ISSUES.txt", "4C9464742054A12A94A8CFA24BE9464816386C7AB672E6F5472A50F4F8FF0049" },
                { @"licenses\ASSET_LICENSES.md", "2071BD6DFD40A28CA6BCD6B0F619115F17DBC3851A077E2A91EB952F45364335" },
                { @"licenses\Godot-LICENSE.txt", "0CC27400B8DA8C06BB35350422C14715647CD2632C138921FD49CAA6610A1EF6" },
                { @"licenses\Godot-COPYRIGHT.txt", "20D4FFBAC283F89EEA28CC5395D9B4E62DEA3647A87F1B75A93A78A76C9219F5" },
                { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
                { @"licenses\credits.json", "805A357EF89922E398CAFC7C463D58AA7FB95906E4761A494428569905FB8356" },
                { @"OneMoreShift-Uninstall.exe", "4BA7F1B451D7A4F4ACCB909F06464CAC7CB4F1F83659F5D0533813CCA12C2464" },
            } },
            { "0.3.1", Package("3D6BFDE8DB7F7D94C2EE621597A999FBCAB163C8D0812461B1BC15578EED62D7",
                               "8C74E9828213CFC39E9D27BB896660EA00A68F87C513317ECD8B816ECC1A79BE",
                               "10721198AEEFE6B1310285A784F5951DE5007933B14B159A9032B1EE961EBEBC") },
            { "0.3.2", Package("864AA1621792C1B2AEC4CC1171FAA2A2AA69D4AC6F09E9DC16C8FCCC12A1D0CA",
                               "FA5F87D5FB53E9FFE72373FE4C9CE91EAF0954F3AE8F2CA2552E1CB5A6952115",
                               "0B8298C7E18F10D4492E6CC175CB2755ABD255069D0CB23FB4947272E89E0C82") },
        };
        // Version being replaced by the running upgrade; used to verify and roll back the registry entry.
        internal static string From;
        internal static bool Supports(string version) { return version != null && Previous.ContainsKey(version); }

        internal static void WaitForGame(Profile p, string argument) {
            int pid;
            Profile.Require(Int32.TryParse(argument, NumberStyles.None, CultureInfo.InvariantCulture, out pid) &&
                pid > 0 && pid.ToString(CultureInfo.InvariantCulture) == argument, "Invalid game process ID.");
            Process game;
            try { game = Process.GetProcessById(pid); }
            catch (ArgumentException) { return; } // The game can exit before setup initializes.
            using (game) {
                try {
                    if (game.HasExited) return;
                    string path = game.MainModule.FileName;
                    Profile.Require(Profile.Same(path, Profile.Child(p.Root, Profile.Game)),
                                    "The update did not come from this installed game.");
                } catch (InvalidOperationException) {
                    if (game.HasExited) return;
                    throw;
                } catch (System.ComponentModel.Win32Exception) {
                    if (game.HasExited) return;
                    throw;
                }
                Profile.Require(game.WaitForExit(45000), "The game is still running.");
            }
        }

        internal static void RestartVerified(Profile p) {
            // Retain read locks on both executable files across validation and launch.
            string game = Profile.Child(p.Root, Profile.Game);
            string plugin = Profile.Child(p.Root, "libwebrtc_native.windows.template_release.x86_64.dll");
            using (File.OpenRead(game))
            using (File.OpenRead(plugin)) {
                foreach (var item in Payload.Files)
                    Profile.Require(Profile.Sha(Profile.Child(p.Root, item.Name)) == item.Hash,
                                    "The updated game failed verification.");
                if (p.IsTest) return;
                using (var started = Process.Start(new ProcessStartInfo(game) {
                    WorkingDirectory = p.Root, UseShellExecute = false
                })) Profile.Require(started != null, "Windows could not start the updated game.");
            }
        }

        internal static void UpdateAndRestart(Profile p, string argument) {
            Profile.Require(p.Registered(), "This update requires an existing installation.");
            string current;
            using (var hive = p.RegistryRoot())
            using (var key = hive.OpenSubKey(Profile.RegistryPath))
                current = key.GetValue("DisplayVersion") as string;
            Profile.Require(Supports(current), "This installation cannot be upgraded by this installer.");
            WaitForGame(p, argument);
            Run(p, current, delegate(int value) { });
            RestartVerified(p);
        }

        internal static string Run(Profile p, string from, Action<int> progress) {
            From = from;
            bool desktop;
            using (var hive = p.RegistryRoot())
            using (var key = hive.OpenSubKey(Profile.RegistryPath))
                desktop = Equals(key.GetValue("DesktopShortcut"), 1);
            var expected = Previous[from];
            var files = new List<string>();
            foreach (var item in expected) {
                var path = Profile.Child(p.Root, item.Key);
                Profile.Require(File.Exists(path) && Profile.Sha(path) == item.Value,
                    "The existing installation has been modified. Nothing was overwritten.");
                files.Add(path);
            }
            // Earlier packages created German Start menu names; the new package creates English ones.
            var links = new Dictionary<string,string>(from == "0.3.1" || from == "0.3.2" ? p.LegacyLinks : p.Links);
            if (desktop) links.Add(p.DesktopLink, Profile.Game);
            foreach (var item in links)
                Profile.Require(p.Shortcut(item.Key, item.Value, false, true), "A shortcut has been modified.");
            // Refuse to touch a running copy. Never interrupt a game or its save operations.
            string game = Profile.Child(p.Root, Profile.Game);
            try {
                using (var handle = File.Open(game, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) { }
            } catch (IOException) {
                throw new InvalidOperationException("Please close One More Shift and start the update again.");
            }
            string suffix = ".oms-" + Guid.NewGuid().ToString("N") + ".bak";
            var saved = new List<string>();
            try {
                foreach (string original in files.Concat(links.Keys)) {
                    Profile.Guard(original);
                    Profile.Guard(original + suffix);
                    File.Move(original, original + suffix);
                    saved.Add(original);
                }
                Operation.Extract(p, desktop, progress, true);
            } catch {
                foreach (var original in saved) {
                    Profile.Guard(original);
                    Profile.Guard(original + suffix);
                    File.Move(original + suffix, original);
                }
                throw;
            }
            foreach (var original in saved) Profile.RemoveFile(original + suffix);
            return "One More Shift has been updated. Your saves are kept.";
        }
    }
}
