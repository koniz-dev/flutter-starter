# Đánh giá lại Flutter Starter — 2026-12-03

Codebase bám tốt mục tiêu một starter dùng được ngay, giữ Clean Architecture, thay adapter qua contract và có đường tùy biến/kiểm chứng rõ ràng. Đợt rà soát này tìm thấy hai khoảng trống chức năng ở vòng đời tài nguyên và observability; cả hai đã được file issue, sửa theo thứ tự ưu tiên, merge, nghiệm thu và đóng. Chưa có cơ sở từ các finding này để đề xuất viết lại kiến trúc hoặc thêm vendor dependency.

Baseline:9766b15102ecef5bb09e730034b1f12f08ad4456.
Main sau sửa:f079683103e0608bb97c6346c199a2910e699f34; tracked tree sạch; danh sách issue mở rỗng khi kết thúc (`final-queue.json`).

## Đối chiếu tinh thần và mục tiêu

| Mục tiêu | Đánh giá và bằng chứng |
|---|---|
| Cấu hình và thay adapter thay vì viết lại app | Các seam HTTP/storage/startup đã có consumer thực tế và recipe thay thế. Rà lại composition root, storage/auth wiring và contracts map; test startup override và full gate vẫn pass. Không đánh đồng việc có interface với việc đã thay được backend. |
| Clean Architecture và một codebase duy nhất | Giữ hướng phụ thuộc domain/data/presentation và composition root; import-rule tests chạy trong full gate. Hai fix mới không mở thêm variant hay vendor dependency. |
| Chạy được trước khi có backend, mặc định không phụ thuộc vendor | Demo/no-op wiring vẫn giữ nguyên; không bật remote telemetry hoặc kết nối backend ngoài ý muốn. Đợt này kiểm tra source và host tests; không ghi nhận lại Patrol cũ thành một lượt mới. |
| Cấu hình release và tài nguyên networking có kiểm soát | Các guard/TLS/redirect policy được giữ nguyên. Finding1441 đã sửa subscription/transport theo từng attempt;85 test realtime, real loopback/TLS/pinning và G3 review không thấy regression. Không khẳng định đã quan sát cross-user leak trong provider mặc định. |
| Tùy biến/strip/rename có cơ chế kiểm chứng | Mỗi PR mới pass cả5Strip analyzer/test jobs, gồm renamed-both. Các lượt manual/Mason/Windows/build smoke trước đó nằm trong evidence1439; không gọi chúng là lượt mới trên head này. |
| Observability phản ánh đúng app đang chạy | Finding1442 đã sửa trace theo screen/route/service mới trên cùng widget element.111 test performance pass;45 lượt PASS của9 regression mới trên5Strip variants. Vendor dashboard thực tế vẫn thuộc tích hợp của app sử dụng starter. |

## Finding và xử lý theo ưu tiên

Cả hai là P2, không có quan hệ unblock; xử lý issue cũ trước theo thứ tự của maintainer.

| Issue | Vấn đề đã tái hiện | Kết quả |
|---|---|---|
| [1441](https://github.com/koniz-dev/flutter-starter/issues/1441) | Channel đã disconnect vẫn chuyển tiếp message đến muộn; pinned/HTTPS-only HttpClient của handshake không được giải phóng | Đã đóng; [PR1443](https://github.com/koniz-dev/flutter-starter/pull/1443), merge0e1a5e46e684cfb6eaa28e9b581b97eed7498a17; [evidence](../issue-1441/README.md).8 regression fail trước fix;85 focused PASS sau fix;40 new-case PASS trên5Strip; independent review và G3 không có finding. |
| [1442](https://github.com/koniz-dev/flutter-starter/issues/1442) | Wrapper đổi màn hình/route/adapter vẫn giữ trace cũ; no-op ban đầu không chuyển sang adapter mới | Đã đóng; [PR1444](https://github.com/koniz-dev/flutter-starter/pull/1444), mergef079683103e0608bb97c6346c199a2910e699f34; [evidence](../issue-1442/README.md).Regression trước fix1PASS/8FAIL, sau fix111 performance PASS; optional independent review không có finding. |

## Gate cuối

- Flutter3.50.1/Dart3.14.0 theo SDK đã kiểm thử của repo; SDK toàn cục không thay đổi.
- Full local --ci audit cuối:5069PASS/14skip,seed1442,12:16;5752/5902=97.45%;codegen/format/analyzer/tracked-tree gate sạch.
- PR1444:6/6 check SUCCESS;Quality5067PASS/16skip,seed289951347,97.45%;5Strip PASS.
- Postmerge acceptance cuối:5068PASS/14skip,08:58,exit0;format/analyzer sạch;--no-goldens,zero PNG.
- Self-QA, kiểm tra artifact/JSON và credential-pattern scan hoàn tất; evidence1441 ee0c934f32a và1442 4dd905b9555 đã push trước khi đóng issue. Changelog8966a89ee5f/7923c0216ed đã push trên maintainers.

## Phạm vi và giới hạn

Đây là rà soát source có mục tiêu và adversarial probe, không phải khẳng định kiểm chứng toàn bộ mọi môi trường. Đã đọc README, hub/stack/contracts map, composition/storage/auth wiring, config, realtime lifecycle, logging, performance wrappers và các test liên quan; sau sửa chạy full local/PR/postmerge gates ở trên.

`probes.dart` và `probes.log` giữ lại3 test failure trên baseline:late message,unclosed owned client và catalog->checkout chỉ tạo trace catalog. Chạy lại bằng cách đặt probe ở `.git/codex-issue-work/audit-20261203/review_probe_test.dart` rồi `flutter test --reporter expanded` với đường dẫn đó. Probe dùng seam có kiểm soát để chứng minh cơ chế; không đại diện cho một sự cố trên thiết bị thật.

Backend thật, signing/store, vendor SDK/dashboard và hành vi thiết bị/OS cụ thể vẫn cần xác nhận trong app của người dùng starter. Đây là giới hạn tích hợp đã nêu rõ, không phải các issue chưa được thử rồi bỏ qua. Không có finding đã xác nhận nào của đợt này còn mở hoặc bị chuyển sang needs-uat để né kiểm thử.
