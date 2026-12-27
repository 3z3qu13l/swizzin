<?php
// Public download of a share: nginx opens /share.php/<id>-<token> with the PHP of the user the id is of (REMOTE_USER), and
// passes the token as PATH_INFO
use Flm\Helper;
use Flm\Share\FileManagerShare;

$token = $_SERVER['PATH_INFO'] ?? '';
if (!preg_match('/^[A-Za-z0-9]{32}$/D', $token)) {
    http_response_code(404);
    die('No such file or it expired');
}
include __DIR__ . '/boot.php';

try {
    $c = new FileManagerShare(array_merge(Helper::getConfig(), ['share' => include __DIR__ . '/conf.php']));
    $c->downloadShare($token);
} catch (Throwable $err) {
    FileUtil::toLog($err);
    http_response_code(404);
    die('No such file or it expired');
}
