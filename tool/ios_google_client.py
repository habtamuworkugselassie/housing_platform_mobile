#!/usr/bin/env python3
"""Adds the iPhone "Sign in with Google" settings to ios/Runner/Info.plist.

    python3 tool/ios_google_client.py <ios-client-id> [path/to/Info.plist]

Google's iOS sign-in needs two entries the app cannot set at run time:
  - GIDClientID: the iOS OAuth client id (Google Cloud > Credentials > iOS client for
    com.ethiobuildconnect.housingplatformapp);
  - a URL scheme that is the reversed client id (com.googleusercontent.apps.<number>-<hash>),
    so Google can hand the user back to the app. Without it the app closes when the button
    is tapped.

The same id goes to the Dart side as --dart-define=GOOGLE_IOS_CLIENT_ID, which shows the
button on iPhone (lib/core/config/google_config.dart). codemagic.yaml runs this before
`flutter build ipa`. Running it again changes nothing.
"""
import plistlib
import re
import sys

SUFFIX = '.apps.googleusercontent.com'


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    client_id = sys.argv[1].strip()
    path = sys.argv[2] if len(sys.argv) > 2 else 'ios/Runner/Info.plist'
    if not re.fullmatch(r'[0-9]+-[a-z0-9]+' + re.escape(SUFFIX), client_id):
        print(f'"{client_id}" is not a Google OAuth client id (<number>-<hash>{SUFFIX}).')
        return 1
    scheme = 'com.googleusercontent.apps.' + client_id[: -len(SUFFIX)]

    with open(path, 'rb') as f:
        plist = plistlib.load(f)
    plist['GIDClientID'] = client_id
    types = [t for t in plist.get('CFBundleURLTypes', [])
             if not any(s.startswith('com.googleusercontent.apps.') for s in t.get('CFBundleURLSchemes', []))]
    types.append({'CFBundleTypeRole': 'Editor', 'CFBundleURLName': 'google-sign-in', 'CFBundleURLSchemes': [scheme]})
    plist['CFBundleURLTypes'] = types
    with open(path, 'wb') as f:
        plistlib.dump(plist, f)
    print(f'{path}: GIDClientID set, URL scheme {scheme}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
