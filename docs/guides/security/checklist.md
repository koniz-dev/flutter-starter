# Security Checklist

Quick reference checklist for security hardening. Check off items as you complete them.

Items marked **(shipped)** are already implemented in this starter; the box is
for confirming you have configured them for your deployment, not for writing
them.

---

## Critical (Must Fix Before Production)

### Authentication & Authorization
- [ ] Confirm the logging interceptor redaction **(shipped)** covers your
      header names and payload shapes - it matches a fixed key and header set
- [ ] Implement token expiration checking
- [ ] Add session timeout mechanism
- [ ] Test token refresh flow thoroughly

### Data Protection
- [ ] **Configure SSL certificate pinning (shipped)** - set
      `API_SSL_FINGERPRINTS` and `ENABLE_SSL_PINNING` in your environment.
      The adapter is built by `SslPinning.createAdapter()`; with no
      fingerprints it pins nothing, logs `SSL PINNING MISCONFIGURED` and
      asserts in debug builds, and a release build refuses to start
      <!-- symbol: lib/core/network/ssl_pinning.dart SslPinning -->
- [ ] Encrypt sensitive data at rest (if required)
- [ ] Remove sensitive data from crash reports

### Code Security
- [ ] **Confirm no env file is bundled as an asset (shipped)** - run
      `dart run tool/check_env_assets.dart` **on the tree you are about to
      build**, every release. Flutter asset lists are not build-mode scoped, so
      a `.env` in `pubspec.yaml` ships in the release APK, the release IPA and
      the web build - and so does anything sitting inside a declared directory
      such as `assets/config/`, with no pubspec entry naming it. The check reads
      the tree as it is when it runs. It is now also on the release-build path:
      `scripts/ci/build_all.sh` runs it before the first build, and
      `deploy-android.yml`, `deploy-ios.yml` and every job of `deploy-web.yml`
      run it as a **Guard against a bundled secrets file** step before theirs.
Running
      it by hand is still the habit to keep: those paths cover the artifact, not
      the tree you are about to hand to them.
      Use `--dart-define-from-file=.env` on native; on web, keep secrets on the
      server. See
      [Never ship a secret in the bundle](../configuration.md#never-ship-a-secret-in-the-bundle)
- [ ] **Enable Dependabot alerts and security updates** - repository
  **Settings -> Advanced Security**: Dependency graph, Dependabot alerts,
  Dependabot security updates. A repository created from the template starts
  with them off; `.github/dependabot.yml` ships only version updates. Alerts
  cover the pub packages in `pubspec.lock`, not GitHub Actions versions (those
  are `dependabot.yml`'s weekly updates) and not native plugin dependencies.
  Steps: [Fork and customize, section 6](../onboarding/fork-and-customize.md#6-turn-on-dependabot-alerts).
- [ ] **Confirm no private key material is tracked (shipped)** - the same policy
      as the `.env` item above, enforced one step earlier. `.gitignore` ignores
      `*.pem`, `*.key`, `*.pfx`, `*.p12`, `*.p8`, `*.jks`, `*.keystore`,
      `*.mobileprovision`, `*.provisionprofile`, `*.cer` and
      `*.certSigningRequest`, so git will not track one by accident; and
      `tool/check_env_assets.dart` refuses to let the private ones
      (`secretAssetExtensions`: `.pem`, `.key`, `.pfx`, `.p12`, `.p8`, `.jks`,
      `.keystore`, `.mobileprovision`, `.provisionprofile`) be declared as a
      Flutter asset. Run
      `git ls-files | grep -iE '\.(pem|key|pfx|p12|p8|jks|keystore)$'` before a
      release; it must print nothing. A file that is already tracked stays
      tracked - `.gitignore` does not retroactively untrack it - so if that
      command prints anything, `git rm --cached` it and rotate the key, because
      it is in the history. `*.crt` and `*.der` are deliberately trackable: a
      certificate is the public half, and pinning may legitimately ship one.
- [ ] **Enable code obfuscation for release builds**
- [ ] **Create your upload keystore and `android/key.properties`** (the build never debug-signs; it refuses a release without them - see [Release signing](../../deployment/android-deployment.md#release-signing))
- [ ] Add production build guards (prevent debug code in production)
- [ ] Review and remove any hardcoded secrets/API keys
- [ ] Add R8 keep rules only if a release build breaks (R8 already runs on release - see [R8 / ProGuard](./implementation.md#r8--proguard))

### Platform Security
- [ ] Network security config (Android) and App Transport Security (iOS) only if a WebView or native SDK needs them - they do not cover the app's Dio/WebSocket traffic (see [Network Security Config](./implementation.md#6-network-security-config))
- [ ] **Add security headers to web version**
- [ ] Disable backup for Android (or configure backup rules)
- [ ] Configure proper AndroidManifest.xml security settings

---

## High Priority (Fix Within 1-2 Sprints)

### Authentication & Authorization
- [ ] Add biometric authentication option
- [ ] Implement device fingerprinting for fraud detection
- [ ] Add rate limiting for authentication endpoints

### Data Protection
- [ ] Implement request/response encryption for sensitive endpoints
- [ ] Add clipboard protection (auto-clear sensitive data)
- [ ] Implement secure file storage for sensitive documents

### Code Security
- [ ] **Add root/jailbreak detection**
- [ ] Implement anti-tampering checks
- [ ] Add debugger detection
- [ ] Add scanning for native (Gradle, CocoaPods) dependencies, which Dependabot alerts on `pubspec.lock` do not see

### Platform Security
- [ ] Configure Android App Links
- [ ] Configure iOS Associated Domains
- [ ] Add screenshot prevention for sensitive screens
- [ ] Implement secure deep linking

---

## Medium Priority (Fix Within 1 Month)

### Compliance
- [ ] **Implement GDPR consent management**
- [ ] **Add data deletion functionality** (Right to be Forgotten)
- [ ] **Add data export functionality** (GDPR requirement)
- [ ] Create privacy policy screen
- [ ] Add cookie consent for web version

### Monitoring
- [ ] Set up security event logging
- [ ] Implement security monitoring/alerting
- [ ] Add suspicious activity detection
- [ ] Set up crash reporting (sanitized)

### Testing
- [ ] Perform penetration testing
- [ ] Test on rooted/jailbroken devices
- [ ] Test SSL pinning with proxy tools
- [ ] Security-focused code review
- [ ] Dependency vulnerability scan

---

## Pre-Production Checklist

### Build Configuration
- [ ] Release builds use obfuscation
- [ ] Release builds properly signed
- [ ] Debug info files stored securely
- [ ] Environment variables properly configured
- [ ] No debug code in production builds

### Network Security
- [ ] SSL pinning fingerprints set and verified against a proxy
- [ ] No cleartext traffic in production: a release `BASE_URL` is `https` and realtime URLs are `wss://` (enforced at startup and in `RawWebSocketClientImpl`, on every platform)
- [ ] Certificate fingerprints stored securely

### Data Security
- [ ] All sensitive data in secure storage
- [ ] Logs sanitized (no tokens, passwords, etc.)
- [ ] Crash reports sanitized
- [ ] Backup rules configured

### Platform Security
- [ ] Android security configs in place
- [ ] iOS security configs in place
- [ ] Web security headers configured
- [ ] Root/jailbreak detection active

### Compliance
- [ ] GDPR consent flow implemented
- [ ] Privacy policy accessible
- [ ] Data deletion available
- [ ] Data export available

### Testing
- [ ] Security testing completed
- [ ] Penetration testing done
- [ ] All security tests passing
- [ ] Documentation updated

---

## Ongoing Security Tasks

### Weekly
- [ ] Review security logs
- [ ] Check for dependency updates
- [ ] Review error reports for security issues

### Monthly
- [ ] Dependency vulnerability scan
- [ ] Review access logs
- [ ] Update security documentation
- [ ] Review and rotate API keys (if applicable)

### Quarterly
- [ ] Full security audit
- [ ] Penetration testing
- [ ] Review and update security policies
- [ ] Team security training

### Annually
- [ ] Comprehensive security review
- [ ] Third-party security audit
- [ ] Update security certifications
- [ ] Review compliance requirements

---

## Incident Response Checklist

If a security incident occurs:

- [ ] **Immediately:** Revoke all affected tokens
- [ ] **Immediately:** Notify security team
- [ ] **Within 1 hour:** Assess scope of breach
- [ ] **Within 4 hours:** Contain the threat
- [ ] **Within 24 hours:** Notify affected users (if required)
- [ ] **Within 48 hours:** Notify regulatory bodies (if required)
- [ ] **Within 1 week:** Complete investigation
- [ ] **Within 2 weeks:** Implement fixes
- [ ] **Within 1 month:** Post-incident review

---

## Security Resources

### Documentation
- [ ] Security audit report reviewed
- [ ] Implementation guide reviewed
- [ ] Team trained on security practices
- [ ] Incident response plan documented

### Tools Setup
- [ ] Security monitoring tools configured
- [ ] Dependency scanning automated
- [ ] Security testing in CI/CD pipeline
- [ ] Log aggregation configured

---

## Sign-Off

Before deploying to production, ensure:

- [ ] All critical items completed
- [ ] Security testing passed
- [ ] Documentation updated
- [ ] Team trained
- [ ] Monitoring in place

**Reviewed by:** _________________ **Date:** _________

**Approved by:** _________________ **Date:** _________

---

**Last Updated:** November 16, 2025  
**Next Review:** Quarterly or after major releases


