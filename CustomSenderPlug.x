// process(String $subject, String $message, long $pcode, String $projectName, String $oname, int $levelValue, String $levelText, String $eventTitle, String $eventMessage, String $value, String $product, long $eventId, String $uuid, String $status, CustomEventBox $box) throws Exception {
        // 플러그인 복사부분 시작
        // 플러그인 동작 여부 false로 바꿀시 동작하지 않음
        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"]####### ITSM PLUGIN Start #######");

        String subject =$subject;
        String message = $message;
        long pcode = $pcode;
        String projectName = $projectName;
        String oname = $oname;
        int levelValue = $levelValue;
        String levelText = $levelText;
        String eventTitle = $eventTitle;
        String eventMessage = $eventMessage;
        String value = $value;
        String product = $product;
        long eventId = $eventId;
        String uuid = $uuid;
        String status = $status;
        io.whatap.notihub.delivery.CustomEventBox box = $box;
// $level : Critical = 30, Warning = 20, Info = 10, None = 0
// $product : APM, SMS, DB, BSM, CLOUD, CPM, WPM, VR, BROWSER, MOBILE
// $status : ON, OFF

        boolean onOff = true;
        if(onOff) {

            if (eventTitle.startsWith("TEST:")) {
                log("[CustomSenderPlug][ITSM plugin]["+uuid+"] TEST Event skip. EventTitle: " + eventTitle);
                return;
            }
            /* 파주·광주 개발 프로젝트(코드 113) → 허용 불가 목록 */
            java.util.List notAllowedProjectCodes =
                    java.util.Arrays.asList(new java.lang.Long[] { new java.lang.Long(113L) });

            /* primitive long 값(pcode)을 명시적으로 Long 객체로 변환 */
            if (notAllowedProjectCodes.contains(new java.lang.Long(pcode))) {
                log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] 이벤트 필터링: 허용되지 않은 프로젝트 코드로 전송 생략 프로젝트코드=" +pcode);
                return;
            }

            // 전송할 대상 시스템 endpoint
            String requestURL = "https://hmgitsm.service-now.com/api/now/table/u_monitoring_incident?sysparm_display_value=true";
            try {
                // levelValue : Critical = 30, Warning = 20, Info = 10, None = 0
                // status : ON, OFF
                // on,off 모두 필요할 경우 && "ON".equals(status) 제외
                if(levelValue == 30 && "ON".equals(status)) {

                    // ===== CMDB 조회 단계 추가 =====
                    // CMDB에서 실제 호스트명(sys_id)을 조회하여 ITSM에 매칭
                    String resolvedCiSysId = null;
                    String cmdbBaseUrl = "https://hmgitsm.service-now.com";

                    // CMDB 인증 정보 - 환경변수 사용 시: String cmdbUser = java.lang.System.getenv("CMDB_USER");
                    String cmdbUser = "H139000WHATAP";

                    // CMDB 패스워드 - 환경변수 사용 시: String cmdbPass = java.lang.System.getenv("CMDB_PASSWORD");
                    String cmdbPass = "yTg5q%>jT,[iGeqQII@@lB3muBf0Lb{lgI?u-bRx3JMdltv>,UR4p7rcR;12AwIS**(MIL#MQ5<]%GtWN8ItY[>A0K!EeKUL0GV&";

                    // 회사 ID 필터 - 환경변수 사용 시: String companyId = java.lang.System.getenv("CMDB_COMPANY_ID");
                    // 설정하지 않으면 회사 필터링 없이 전체 CMDB 조회
                    String companyId = "";

                    // 소스 IP - 환경변수 사용 시: String srcIp = java.lang.System.getenv("CMDB_SRC_IP");
                    // IP 매칭이 필요한 경우: $box의 메타데이터에서 추출하거나 환경변수 설정
                    // 예: String srcIp = (String) $box.getEventPack().getAttr().get("oid");
                    String srcIp = "";

                    // oname 가공: "hostname [그룹명]" 형식에서 hostname만 추출
                    String hostCandidate = oname;
                    if (hostCandidate != null) {
                        int bracketPos = hostCandidate.indexOf(" [");
                        if (bracketPos > -1) {
                            hostCandidate = hostCandidate.substring(0, bracketPos).trim();
                        } else {
                            hostCandidate = hostCandidate.trim();
                        }
                    }

                    try {
                        if (hostCandidate != null && !hostCandidate.trim().isEmpty()) {
                            String host = hostCandidate.trim().toLowerCase();
                            String shortHost = host.contains(".") ? host.substring(0, host.indexOf('.')) : host;

                            // 사내 도메인 suffix 목록
                            java.lang.String[] suffixes = new java.lang.String[] { "hec.co.kr", "hec3d.com" };
                            String fqdn = host.contains(".") ? host : (shortHost.isEmpty() ? "" : shortHost + "." + suffixes[0]);

                            // Encoded Query 구성 (NO generics, use raw types)
                            java.lang.StringBuilder q = new java.lang.StringBuilder();
                            java.util.List ors = new java.util.ArrayList();
                            if (!fqdn.isEmpty()) {
                                ors.add("name=" + fqdn);
                                ors.add("fqdn=" + fqdn);
                            }
                            if (!shortHost.isEmpty()) {
                                ors.add("name=" + shortHost);
                            }

                            // String.join 대신 수동 조합 (Javassist 호환)
                            if (ors.size() > 0) {
                                q.append("(");
                                for (int idx = 0; idx < ors.size(); idx++) {
                                    if (idx > 0) q.append("^OR");
                                    q.append((java.lang.String)ors.get(idx));
                                }
                                q.append(")");
                            }

                            // 클래스/상태/회사 스코프
                            if (q.length() > 0) q.append("^");
                            q.append("sys_class_nameINWindows Server,Linux Server,cmdb_ci_server,cmdb_ci_computer");
                            if (q.length() > 0) q.append("^");
                            q.append("(operational_status=운영중^ORoperational_status=In Operation)");
                            if (companyId != null && !companyId.isEmpty()) {
                                q.append("^companyIN").append(companyId);
                            }

                            String encodedQuery = java.net.URLEncoder.encode(q.toString(), java.nio.charset.StandardCharsets.UTF_8.name());
                            String fields = java.net.URLEncoder.encode("name,sys_id,ip_address,sys_class_name,operational_status,fqdn", "UTF-8");
                            String limit  = "50";
                            String tableName = java.net.URLEncoder.encode("cmdb_ci", "UTF-8");

                            String cmdbUrl = cmdbBaseUrl + "/api/global/cmdb_interface/cmdb_ci?query=" + encodedQuery +
                                           "&fields=" + fields + "&limit=" + limit + "&tableName=" + tableName;

                            org.apache.http.client.HttpClient cmdbClient = org.apache.http.impl.client.HttpClientBuilder.create().build();
                            org.apache.http.client.methods.HttpGet getRequest = new org.apache.http.client.methods.HttpGet(cmdbUrl);
                            getRequest.setHeader("Accept", "application/json");
                            getRequest.setHeader("Content-Type", "application/json");

                            // Basic Auth
                            String basicAuth = cmdbUser + ":" + cmdbPass;
                            String cmdbAuthHeader = "Basic " + io.whatap.util.Base64.encode(basicAuth.getBytes(java.nio.charset.StandardCharsets.UTF_8));
                            getRequest.setHeader("Authorization", cmdbAuthHeader);

                            org.apache.http.HttpResponse cmdbResp = cmdbClient.execute(getRequest);
                            String cmdbBody = org.apache.http.util.EntityUtils.toString(cmdbResp.getEntity(), java.nio.charset.StandardCharsets.UTF_8);

                            if (cmdbResp.getStatusLine().getStatusCode() >= 200 && cmdbResp.getStatusLine().getStatusCode() < 300) {
                                org.json.JSONObject cmdbJson = new org.json.JSONObject(cmdbBody);
                                org.json.JSONObject cmdbResult = cmdbJson.optJSONObject("result");

                                if (cmdbResult != null && "SUCCESS".equalsIgnoreCase(cmdbResult.optString("status"))) {
                                    org.json.JSONArray cmdbData = cmdbResult.optJSONArray("data");

                                    if (cmdbData != null && cmdbData.length() > 0) {
                                        // 타이브레이커: 1) IP 일치 2) FQDN 완전일치 3) shortHost 일치 4) 첫번째
                                        java.util.List candidateList = new java.util.ArrayList();
                                        for (int i=0; i<cmdbData.length(); i++) {
                                            candidateList.add(cmdbData.getJSONObject(i));
                                        }

                                        // 1. IP 일치 우선
                                        if (srcIp != null && !srcIp.isEmpty()) {
                                            java.util.List byIpList = new java.util.ArrayList();
                                            for (int i=0; i<candidateList.size(); i++) {
                                                org.json.JSONObject obj = (org.json.JSONObject)candidateList.get(i);
                                                if (srcIp.equalsIgnoreCase(obj.optString("ip_address"))) {
                                                    byIpList.add(obj);
                                                }
                                            }
                                            if (byIpList.size() == 1) {
                                                org.json.JSONObject matched = (org.json.JSONObject)byIpList.get(0);
                                                resolvedCiSysId = matched.optString("sys_id", null);
                                                log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] Matched by IP: " + srcIp + " -> sys_id=" + resolvedCiSysId);
                                            } else if (byIpList.size() > 1) {
                                                candidateList = byIpList;
                                            }
                                        }

                                        // 2. FQDN 완전일치
                                        if (resolvedCiSysId == null) {
                                            java.util.List fqdnExactList = new java.util.ArrayList();
                                            for (int i=0; i<candidateList.size(); i++) {
                                                org.json.JSONObject obj = (org.json.JSONObject)candidateList.get(i);
                                                if (!fqdn.isEmpty() && (fqdn.equalsIgnoreCase(obj.optString("name")) ||
                                                                        fqdn.equalsIgnoreCase(obj.optString("fqdn")))) {
                                                    fqdnExactList.add(obj);
                                                }
                                            }
                                            if (fqdnExactList.size() == 1) {
                                                org.json.JSONObject matched = (org.json.JSONObject)fqdnExactList.get(0);
                                                resolvedCiSysId = matched.optString("sys_id", null);
                                                log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] Matched by FQDN: " + fqdn + " -> sys_id=" + resolvedCiSysId);
                                            } else if (fqdnExactList.size() > 1) {
                                                candidateList = fqdnExactList;
                                            }
                                        }

                                        // 3. shortHost 일치
                                        if (resolvedCiSysId == null) {
                                            java.util.List shortExactList = new java.util.ArrayList();
                                            for (int i=0; i<candidateList.size(); i++) {
                                                org.json.JSONObject obj = (org.json.JSONObject)candidateList.get(i);
                                                if (!shortHost.isEmpty() && shortHost.equalsIgnoreCase(obj.optString("name"))) {
                                                    shortExactList.add(obj);
                                                }
                                            }
                                            if (shortExactList.size() == 1) {
                                                org.json.JSONObject matched = (org.json.JSONObject)shortExactList.get(0);
                                                resolvedCiSysId = matched.optString("sys_id", null);
                                                log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] Matched by shortHost: " + shortHost + " -> sys_id=" + resolvedCiSysId);
                                            } else if (shortExactList.size() > 1) {
                                                candidateList = shortExactList;
                                            }
                                        }

                                        // 4. 첫번째 항목 선택
                                        if (resolvedCiSysId == null && candidateList.size() > 0) {
                                            org.json.JSONObject firstMatch = (org.json.JSONObject)candidateList.get(0);
                                            resolvedCiSysId = firstMatch.optString("sys_id", null);
                                            log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] Using first candidate: sys_id=" + resolvedCiSysId);
                                        }
                                    } else {
                                        log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] No CMDB data found for host: " + hostCandidate);
                                    }
                                } else {
                                    log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] CMDB result status not SUCCESS");
                                }
                            } else {
                                log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] CMDB lookup HTTP " + cmdbResp.getStatusLine().getStatusCode() + " body=" + cmdbBody);
                            }
                        }
                    } catch (java.lang.Exception cmdbEx) {
                        log("[CustomSenderPlug][ITSM plugin][CMDB]["+uuid+"] CMDB lookup exception: " + cmdbEx.getMessage());
                        log(cmdbEx);
                    }
                    // ===== CMDB 조회 끝 =====

                    // ===== ITSM 전송 로직 =====
                    org.apache.http.client.HttpClient client = org.apache.http.impl.client.HttpClientBuilder.create().build();
                    org.apache.http.client.methods.HttpPost postRequest = new org.apache.http.client.methods.HttpPost(requestURL);
                    postRequest.setHeader("Accept", "application/json");
                    postRequest.setHeader("Connection", "keep-alive");
                    postRequest.setHeader("Content-Type", "application/json");

                    java.nio.charset.Charset utf8CharSet = java.nio.charset.StandardCharsets.UTF_8;
                    // 아이디와 패스워드 설정
                    String username = "H139000WHATAP";
                    String password = "yTg5q%>jT,[iGeqQII@@lB3muBf0Lb{lgI?u-bRx3JMdltv>,UR4p7rcR;12AwIS**(MIL#MQ5<]%GtWN8ItY[>A0K!EeKUL0GV&";

                    //String password = System.getenv("SERVICENOW_PASSWORD");
                    if (password == null || password.isEmpty()) {
                        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] ERROR: SERVICENOW_PASSWORD 환경변수가 설정되지 않았습니다.");
                        return;
                    }

                    // 인증 문자열 생성 (ID:PASSWORD 형태)
                    String credentials = username + ":" + password;
                    // Base64로 인코딩
                    String encodedCredentials = io.whatap.util.Base64.encode(credentials.getBytes(utf8CharSet));
                    // HTTP 요청을 보낼 때 사용할 Authorization 헤더 값
                    String authorizationHeader = "Basic " + encodedCredentials;


                    org.apache.http.client.config.RequestConfig requestConfig = org.apache.http.client.config.RequestConfig.custom()
                            .setConnectTimeout(5000)
                            .setSocketTimeout(5000)
                            .setConnectionRequestTimeout(5000)
                            .build();
                    postRequest.setConfig(requestConfig);

                    org.json.JSONObject requestBody = new org.json.JSONObject();

//            java.text.SimpleDateFormat simpleDateFormat = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ss");
//            simpleDateFormat.setTimeZone(java.util.TimeZone.getTimeZone("GMT+9"));

//            io.whatap.util.StringKeyLinkedMap attr = box.eventPack.attr;
//            int eventId = io.whatap.util.HashUtil.hash(eventTitle);

//            Object alertId = attr.get("alertId");
//            Object alertType = attr.get("alertType");
//            Object stateful = attr.get("stateful");

                    requestBody.put("u_caller", username);
                    requestBody.put("u_state","1");
                    // requestBody.put("u_description", eventMessage);
                    requestBody.put("u_short_description", eventTitle);

                    // CMDB 조회 결과가 있으면 sys_id 사용, 없으면 기존 방식(hostname) 사용
                    String configurationItem = null;
                    if (resolvedCiSysId != null && !resolvedCiSysId.isEmpty()) {
                        // CMDB에서 조회한 sys_id 사용
                        configurationItem = resolvedCiSysId;
                        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] Using CMDB sys_id for u_configuration_item: " + configurationItem);
                    } else {
                        // CMDB 조회 실패 시 기존 방식: oname 가공
                        // 형태가 "hostname [그룹명]" 이면 'hostname' 부분만 추출
                        configurationItem = oname;
                        if (configurationItem != null) {
                            int bracketPos = configurationItem.indexOf(" [");
                            if (bracketPos > -1) {
                                configurationItem = configurationItem.substring(0, bracketPos).trim();
                            } else {
                                configurationItem = configurationItem.trim();
                            }
                        }
                        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] CMDB lookup failed, using hostname from oname: " + configurationItem);
                    }

                    log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] original oname = " + oname + ", u_configuration_item=" +  configurationItem);
                    requestBody.put("u_configuration_item", configurationItem);
                    //2025.03.20 u_service 공란 처리
                    //requestBody.put("u_service", projectName);
                    requestBody.put("u_service", "");
                    //담당자가 바뀔시 수정 필요
                    String uAssignee = "";
                    if(!"SMS".equals(product)) {
                        uAssignee = "H139002200922";
                    }
                    requestBody.put("u_assignee", uAssignee);
                    long timestamp = box.getEventPackTime();
                    java.util.Date date = new java.util.Date(timestamp);
                    java.text.SimpleDateFormat sdf = new java.text.SimpleDateFormat("yyyyMMdd HH:mm:ss");
                    sdf.setTimeZone(java.util.TimeZone.getTimeZone("Asia/Seoul"));
                    java.lang.StringBuilder sb = new java.lang.StringBuilder();
                    //---
                    sb.append("<strong>■ 알림 제목 :</strong> ").append(eventTitle).append("<br>");
                    sb.append("<strong>■ 심각도 :</strong> ").append(levelText).append(" (").append((levelValue == 30 ? "C" : levelValue == 20 ? "W" : "I")).append(")").append("<br>");
                    sb.append("<strong>■ 발생 시간 :</strong> ").append(sdf.format(date)).append("<br>");
                    sb.append("<strong>■ 대상 서버 :</strong> ").append(configurationItem).append("<br>");
                    sb.append("<strong>■ 사용자 정보 :</strong> ").append(uAssignee).append("<br>");
                    sb.append("<strong>■ 메시지 내용 :</strong> ").append(eventMessage).append("<br>");
                    String metricThreshold = (String) box.getMetricThreshold() == null ? "" : (String) box.getMetricThreshold();
                    sb.append("<strong>■ 경고(치명적) 임계치 :</strong> ").append(metricThreshold).append("<br>");
                    String eventRule = (String) box.getEventPack().getAttr().get("eventRule");
                    sb.append("<strong>■ 이벤트 발생 조건 :</strong> ").append(eventRule).append("<br>");

                    requestBody.put("u_description", sb.toString());
                    String _data = requestBody.toString();
                    log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] Request data => " + requestBody.toString(4));
                    postRequest.setHeader("Authorization", authorizationHeader);
                    postRequest.setEntity(new org.apache.http.entity.StringEntity(_data , "UTF-8"));

                    org.apache.http.HttpResponse response = client.execute(postRequest);
                    String body = new org.apache.http.impl.client.BasicResponseHandler().handleResponse(response);


                    if (response.getStatusLine().getStatusCode() <= 230) {
                        org.json.JSONObject res = new org.json.JSONObject(body);
                        String incidentNumber = res.getJSONObject("result")
                                .getJSONObject("sys_target_sys_id")
                                .getString("display_value");
                        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] Incident Created: " + incidentNumber);
                    } else {
                        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] ERROR: HTTP " + response.getStatusLine().getStatusCode());
                        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] Response: " + body);
                    }
                }
            } catch (Exception e) {
                log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] ERROR message : " + e.getMessage());
                log(e);
            }
        }

        log("[CustomSenderPlug][ITSM plugin]["+$uuid+"] ####### ITSM PLUGIN End #######");
        //} plugin end
        // 플러그인 복사부분 종료
