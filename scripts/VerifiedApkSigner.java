// SPDX-License-Identifier: AGPL-3.0-or-later

import com.android.apksig.ApkVerifier;
import java.io.File;
import java.security.MessageDigest;
import java.util.HexFormat;

/** Extract the single verified APK signer without parsing localized apksigner output. */
final class VerifiedApkSigner {
    public static void main(String[] args) throws Exception {
        var result = new ApkVerifier.Builder(new File(args[0])).build().verify();
        if (!result.isVerified() || result.getSignerCertificates().size() != 1) {
            throw new SecurityException("Expected one verified APK signer");
        }
        var certificate = result.getSignerCertificates().get(0);
        var digest = MessageDigest.getInstance("SHA-256").digest(certificate.getEncoded());
        System.out.println(HexFormat.of().formatHex(digest));
    }
}
