param(
    [string]$BaseUrl = 'http://127.0.0.1:18081',
    [string]$Database = 'SportHub_ReportTest_20261126',
    [string]$AdminEmail = 'report-admin@example.test',
    [Parameter(Mandatory)][string]$AdminPassword,
    [string]$OutputDirectory = $PSScriptRoot
)
# Run only against the disposable report-test API/database. Requires PowerShell 7 and sqlcmd.
$ErrorActionPreference = 'Stop'
if ($BaseUrl -ne 'http://127.0.0.1:18081' -or $Database -notmatch '^SportHub_ReportTest_\d{8}$') {
    throw 'Safety guard: use the isolated report-test API/database.'
}
$runId = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds().ToString()
$testPassword = 'TestOnly!' + $runId
$rows = [Collections.Generic.List[object]]::new()
$trace = [Collections.Generic.List[object]]::new()
function Api($method, $path, $body = $null, $token = '') {
    $args = @{Uri="$BaseUrl$path"; Method=$method; SkipHttpErrorCheck=$true; TimeoutSec=30}
    if ($token) { $args.Headers = @{Authorization="Bearer $token"} }
    if ($null -ne $body) { $args.Body = $body | ConvertTo-Json -Depth 12 -Compress; $args.ContentType='application/json; charset=utf-8' }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $response = Invoke-WebRequest @args
    $timer.Stop()
    $data = $null
    if ($response.Content) { try { $data = $response.Content | ConvertFrom-Json -Depth 30 } catch { $data = [string]$response.Content } }
    $safe = if ($path -match '^/api/auth/(login|register)$' -and $data.token) {
        @{token='[REDACTED]'; tokenType=$data.tokenType; user=$data.user}
    } else { $data }
    $trace.Add([pscustomobject]@{sequence=$trace.Count+1; method=$method; path=$path; status=[int]$response.StatusCode; elapsedMs=$timer.ElapsedMilliseconds; response=$safe})
    return [pscustomobject]@{Status=[int]$response.StatusCode; Data=$data; Ms=$timer.ElapsedMilliseconds; Path=$path}
}
function Check($id, $name, $expected, $response, [bool]$ok, $actual) {
    $rows.Add([pscustomobject]@{Id=$id; TestCase=$name; ExpectedResult=$expected; ActualResult=$actual; HttpStatus=$response.Status; Result=$(if($ok){'PASS'}else{'FAIL'}); ElapsedMs=$response.Ms})
    Write-Host "$id $($rows[-1].Result) HTTP $($response.Status): $name"
}
function Require($r, $code, $label) { if ($r.Status -ne $code) { throw "$label failed: HTTP $($r.Status): $($r.Data | ConvertTo-Json -Compress -Depth 8)" } }
function Booking($start, $end) { return @{fieldId=$fieldId; bookingDate=$futureDate; startTime=$start; endTime=$end; customerPhone='0900000001'; expectedPlayers=10; notes="Report $runId"} }
try {
    $admin = Api POST '/api/auth/login' @{email=$AdminEmail;password=$AdminPassword}
    Require $admin 200 'Admin fixture login'
    $adminToken = $admin.Data.token
    $aBody = @{email="report-a-$runId@example.test";password=$testPassword;fullName="Report Player A $runId";phone='0900000001'}
    $r = Api POST '/api/auth/register' $aBody
    Check TC01 'Register account' '201; CUSTOMER account created with JWT' $r ($r.Status -eq 201 -and $r.Data.user.id -gt 0 -and $r.Data.user.role -eq 'CUSTOMER' -and $r.Data.token) "userId=$($r.Data.user.id); role=$($r.Data.user.role); JWT present=$([bool]$r.Data.token)"
    Require $r 201 'Player A fixture'
    $aId=$r.Data.user.id
    $b=Api POST '/api/auth/register' @{email="report-b-$runId@example.test";password=$testPassword;fullName='Report Player B';phone='0900000002'}
    Require $b 201 'Player B fixture'; $bId=$b.Data.user.id; $bToken=$b.Data.token
    $owner=Api POST '/api/auth/register' @{email="report-owner-$runId@example.test";password=$testPassword;fullName='Report Owner';phone='0900000003'}
    Require $owner 201 'Owner fixture'; $ownerId=$owner.Data.user.id
    $promote=Api PATCH "/api/admin/users/$ownerId/role" @{role='OWNER'} $adminToken
    Require $promote 200 'Owner role fixture'
    $owner=Api POST '/api/auth/login' @{email="report-owner-$runId@example.test";password=$testPassword}
    Require $owner 200 'Owner login'; $ownerToken=$owner.Data.token
    $r=Api POST '/api/auth/login' @{email=$aBody.email;password=$testPassword}
    Check TC02 'Login' '200; JWT authenticates GET /auth/me' $r ($r.Status -eq 200 -and $r.Data.token -match '^[^.]+\.[^.]+\.[^.]+$') "JWT present=$([bool]$r.Data.token); userId=$($r.Data.user.id)"
    Require $r 200 'Player A login'; $aToken=$r.Data.token
    $r=Api GET '/api/auth/me' $null $aToken
    Check TC03 'Use issued JWT' '200; authenticated profile is Player A' $r ($r.Status -eq 200 -and $r.Data.id -eq $aId) "id=$($r.Data.id); role=$($r.Data.role)"
    $r=Api POST '/api/auth/login' @{email=$aBody.email;password='WrongPassword!'}
    Check TC04 'Reject incorrect password' '401; no JWT' $r ($r.Status -eq 401 -and !$r.Data.token) ($r.Data | ConvertTo-Json -Compress)
    $r=Api POST '/api/auth/register' $aBody
    Check TC05 'Reject duplicate email' '400 or 409; no second account' $r ($r.Status -in 400,409) ($r.Data | ConvertTo-Json -Compress)
    $r=Api GET '/api/bookings/me'
    Check TC06 'Require authentication' '401 without JWT' $r ($r.Status -eq 401) 'Anonymous request to own bookings'
    $r=Api GET '/api/admin/users' $null $aToken
    Check TC07 'Deny player admin access' '403' $r ($r.Status -eq 403) 'Player requested admin user list'
    $field=Api POST '/api/fields' @{name="Report Field $runId";location='Test location';city="ReportCity$runId";pricePerHour=200000;capacity=14;sportType='FOOTBALL';ownerId=$ownerId;venueSource='PARTNER';isAvailable=$true} $adminToken
    Require $field 201 'Field fixture'; $fieldId=$field.Data.id
    $futureDate=(Get-Date).AddDays(7).ToString('yyyy-MM-dd')
    $r=Api GET "/api/fields/search?city=ReportCity$runId&sportType=FOOTBALL"
    Check TC08 'Search fields' '200; search returns the matching test field' $r ($r.Status -eq 200 -and $fieldId -in @($r.Data.id)) "Returned ids=$($r.Data.id -join ','); expected fieldId=$fieldId"
    $r=Api POST '/api/bookings' (Booking '09:00' '10:00') $aToken
    Check TC09 'Create booking' '201; PENDING; total price 200000' $r ($r.Status -eq 201 -and $r.Data.status -eq 'PENDING' -and $r.Data.totalPrice -eq 200000) "bookingId=$($r.Data.id); status=$($r.Data.status); totalPrice=$($r.Data.totalPrice)"
    Require $r 201 'Booking fixture'; $bookingId=$r.Data.id
    $r=Api POST '/api/bookings' (Booking '09:30' '10:30') $bToken
    Check TC10 'Reject overlapping booking' '400; overlapping request rejected' $r ($r.Status -eq 400 -and $r.Data.message -match 'already booked') ($r.Data | ConvertTo-Json -Compress)
    $r=Api PATCH "/api/bookings/$bookingId/cancel" @{reason='Not my booking'} $bToken
    Check TC11 'Deny cancelling another player booking' '403; booking remains PENDING' $r ($r.Status -eq 403) ($r.Data | ConvertTo-Json -Compress)
    $r=Api PATCH "/api/owner/bookings/$bookingId/confirm" $null $ownerToken
    Check TC12 'Owner confirms booking' '200; CONFIRMED' $r ($r.Status -eq 200 -and $r.Data.status -eq 'CONFIRMED') "bookingId=$bookingId; status=$($r.Data.status)"
    $r=Api PATCH "/api/bookings/$bookingId/cancel" @{reason='Report cancellation'} $aToken
    Check TC13 'Cancel booking' '200; CANCELLED' $r ($r.Status -eq 200 -and $r.Data.status -eq 'CANCELLED') "bookingId=$bookingId; status=$($r.Data.status)"
    $r=Api POST '/api/bookings' (Booking '09:00' '10:00') $bToken
    Check TC14 'Reuse cancelled time slot' '201; PENDING on released slot' $r ($r.Status -eq 201 -and $r.Data.status -eq 'PENDING') "replacementId=$($r.Data.id); status=$($r.Data.status)"
    $replacementId=$r.Data.id
    $r=Api PATCH "/api/admin/bookings/$replacementId/confirm" $null $adminToken
    Check TC15 'Admin confirms booking' '200; CONFIRMED' $r ($r.Status -eq 200 -and $r.Data.status -eq 'CONFIRMED') "id=$replacementId; status=$($r.Data.status)"
    $pending=Api POST '/api/bookings' (Booking '11:00' '12:00') $aToken
    Require $pending 201 'Admin reject fixture'; $rejectId=$pending.Data.id
    $r=Api PATCH "/api/admin/bookings/$rejectId/reject" @{reason='Report: field maintenance'} $adminToken
    Check TC16 'Admin rejects booking' '200; CANCELLED; reason saved' $r ($r.Status -eq 200 -and $r.Data.status -eq 'CANCELLED' -and $r.Data.cancellationReason -eq 'Report: field maintenance') "id=$rejectId; status=$($r.Data.status); reason=$($r.Data.cancellationReason)"
    $r=Api GET '/api/bookings/me' $null $aToken
    $saved=@($r.Data | Where-Object id -eq $rejectId)
    Check TC17 'Booking persistence and isolation' '200; rejected booking remains CANCELLED; no Player B booking' $r ($r.Status -eq 200 -and $saved[0].status -eq 'CANCELLED' -and $replacementId -notin @($r.Data.id)) "Own ids=$($r.Data.id -join ','); rejected state=$($saved[0].status)"
    $r=Api POST '/api/matches' @{title="Report Match $runId";sportType='FOOTBALL';fieldId=$fieldId;matchDate=$futureDate;startTime='15:00';endTime='16:00';isRanked=$true;matchMode='TEAM_CHALLENGE'} $aToken
    Check TC18 'Create match' '201; OPEN ranked match with host participant' $r ($r.Status -eq 201 -and $r.Data.status -eq 'OPEN' -and $r.Data.isRanked -and $aId -in @($r.Data.participants.userId)) "id=$($r.Data.id); status=$($r.Data.status); ranked=$($r.Data.isRanked)"
    Require $r 201 'Match fixture'; $matchId=$r.Data.id
    $r=Api POST "/api/matches/$matchId/join" @{teamSide='B';guestCount=0} $bToken
    Check TC19 'Join match' '200; MATCHED; Player B joins' $r ($r.Status -eq 200 -and $r.Data.status -eq 'MATCHED' -and $bId -in @($r.Data.participants.userId)) "status=$($r.Data.status); participants=$($r.Data.participants.userId -join ',')"
    $r=Api POST "/api/matches/$matchId/score/propose" @{hostScore=3;challengerScore=1} $aToken
    Check TC20 'Reject score before match starts' '400' $r ($r.Status -eq 400) ($r.Data | ConvertTo-Json -Compress)
    # Time fixture ONLY: move this isolated match into the past. No score, status, or rating is modified.
    $sql="UPDATE dbo.matches SET match_date=DATEADD(day,-1,CONVERT(date,GETDATE())) WHERE id=$([long]$matchId);"
    $fixtureResult = & sqlcmd -S '(localdb)\MSSQLLocalDB' -E -d $Database -Q $sql -b -l 10 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Time fixture failed: $fixtureResult" }
    $r=Api POST "/api/matches/$matchId/score/propose" @{hostScore=3;challengerScore=1} $aToken
    Check TC21 'Propose match result' '200; PENDING_CONFIRMATION with score 3-1' $r ($r.Status -eq 200 -and $r.Data.scoreStatus -eq 'PENDING_CONFIRMATION' -and $r.Data.proposedHostScore -eq 3 -and $r.Data.proposedChallengerScore -eq 1) "scoreStatus=$($r.Data.scoreStatus); proposed=$($r.Data.proposedHostScore)-$($r.Data.proposedChallengerScore)"
    $r=Api POST "/api/matches/$matchId/score/confirm" $null $aToken
    Check TC22 'Reject self-confirming result' '400; submitter cannot confirm own score' $r ($r.Status -eq 400) ($r.Data | ConvertTo-Json -Compress)
    $r=Api POST "/api/matches/$matchId/score/confirm" $null $bToken
    Check TC23 'Opponent confirms result' '200; COMPLETED; confirmed score 3-1' $r ($r.Status -eq 200 -and $r.Data.status -eq 'COMPLETED' -and $r.Data.hostScore -eq 3 -and $r.Data.challengerScore -eq 1) "status=$($r.Data.status); scoreStatus=$($r.Data.scoreStatus); score=$($r.Data.hostScore)-$($r.Data.challengerScore)"
    $r=Api GET '/api/matches/leaderboard?sportType=FOOTBALL'
    $aRating=@($r.Data | Where-Object userId -eq $aId)[0]; $bRating=@($r.Data | Where-Object userId -eq $bId)[0]
    Check TC24 'Update sport Elo' '200; equal initial 1000 becomes 1016 / 984; 1 match each' $r ($r.Status -eq 200 -and $aRating.eloRating -eq 1016 -and $bRating.eloRating -eq 984 -and $aRating.matchesPlayed -eq 1 -and $bRating.matchesPlayed -eq 1) "A Elo=$($aRating.eloRating), matches=$($aRating.matchesPlayed); B Elo=$($bRating.eloRating), matches=$($bRating.matchesPlayed)"
    $r=Api POST "/api/matches/$matchId/score/confirm" $null $bToken
    Check TC25 'Reject duplicate score confirmation' '400; no second finalization' $r ($r.Status -eq 400) ($r.Data | ConvertTo-Json -Compress)
    $r=Api POST "/api/social/conversations/$bId/messages" @{content='Before friendship'} $aToken
    Check TC26 'Deny chat before friendship' '403' $r ($r.Status -eq 403) ($r.Data | ConvertTo-Json -Compress)
    $r=Api POST "/api/social/requests/$bId" $null $aToken
    Check TC27 'Send friend request' '200; PENDING request created' $r ($r.Status -eq 200 -and $r.Data.id -gt 0 -and $r.Data.status -eq 'PENDING') "requestId=$($r.Data.id); status=$($r.Data.status)"
    Require $r 200 'Friend fixture'; $requestId=$r.Data.id
    $r=Api PATCH "/api/social/requests/$requestId/accept" $null $ownerToken
    Check TC28 'Deny unrelated friend acceptance' '403' $r ($r.Status -eq 403) ($r.Data | ConvertTo-Json -Compress)
    $r=Api PATCH "/api/social/requests/$requestId/accept" $null $bToken
    Check TC29 'Accept friend request' '204' $r ($r.Status -eq 204) 'Recipient accepts request'
    $message="Report ${runId}: need one more player at 18:00"
    $r=Api POST "/api/social/conversations/$bId/messages" @{content=$message} $aToken
    Check TC30 'Send message' '200; message id and original content' $r ($r.Status -eq 200 -and $r.Data.id -gt 0 -and $r.Data.content -eq $message -and $r.Data.senderUserId -eq $aId) "messageId=$($r.Data.id); sender=$($r.Data.senderUserId); content=$($r.Data.content)"
    $messageId=$r.Data.id
    $r=Api GET "/api/social/conversations/$aId/messages" $null $bToken
    Check TC31 'Read persisted message as recipient' '200; same message id/content' $r ($r.Status -eq 200 -and @($r.Data | Where-Object { $_.id -eq $messageId -and $_.content -eq $message }).Count -eq 1) "Message ids=$($r.Data.id -join ',')"
    $r=Api GET '/api/notifications/me' $null $bToken
    $categories=@($r.Data.category)
    Check TC32 'View notifications' '200; BOOKING, FRIEND_REQUEST and CHAT_MESSAGE notifications present' $r ($r.Status -eq 200 -and 'BOOKING' -in $categories -and 'FRIEND_REQUEST' -in $categories -and 'CHAT_MESSAGE' -in $categories) "Count=$(@($r.Data).Count); categories=$($categories -join ',')"
    $notificationId=@($r.Data | Where-Object category -eq 'CHAT_MESSAGE')[0].id
    $r=Api PATCH "/api/notifications/$notificationId/read" $null $bToken
    Check TC33 'Mark notification read' '204' $r ($r.Status -eq 204) "notificationId=$notificationId"
    $r=Api GET '/api/notifications/me' $null $bToken
    Check TC34 'Persist read notification state' '200; isRead=true' $r ($r.Status -eq 200 -and @($r.Data | Where-Object id -eq $notificationId)[0].isRead) "isRead=$(@($r.Data | Where-Object id -eq $notificationId)[0].isRead)"
} finally {
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    $rows | Export-Csv (Join-Path $OutputDirectory 'results.csv') -NoTypeInformation -Encoding utf8BOM
    $rows | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $OutputDirectory 'results.json') -Encoding utf8
    $trace | ConvertTo-Json -Depth 30 | Set-Content (Join-Path $OutputDirectory 'http-evidence.json') -Encoding utf8
    [ordered]@{runId=$runId;timestamp=(Get-Date).ToString('o');baseUrl=$BaseUrl;database=$Database;commit='288bb7356cfca2b4eb58515e891435d9713a7ea2';testCount=$rows.Count;passed=@($rows|Where-Object Result -eq 'PASS').Count;failed=@($rows|Where-Object Result -eq 'FAIL').Count;fieldId=$fieldId;playerA=$aId;playerB=$bId;owner=$ownerId;matchId=$matchId;timeFixture='Only test match_date moved to yesterday via SQL; results/Elo updated through real API'} | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'run-metadata.json') -Encoding utf8
}
