<?php
// Tests of the sealed links of ruTorrent's share plugin (swizzin's Crypt.php): php tests/php/test_share_crypt.php
use Flm\Share\Crypt;

require __DIR__ . '/../../sources/vendor/filemanager-share/src/Crypt.php';

$failed = 0;
function check(string $what, bool $ok): void
{
    global $failed;
    echo ($ok ? 'ok   ' : 'FAIL ') . $what . "\n";
    $failed += $ok ? 0 : 1;
}

function refuses(callable $call): bool
{
    try {
        $call();
    } catch (Throwable $err) {
        return true;
    }
    return false;
}

$share = json_encode(['user', str_repeat('a', 32)]);
Crypt::setEncryptionKey(str_repeat('k', 32));
$link = (new Crypt($share))->getEncoded();
check('a link opens to what was sealed', Crypt::fromEncoded($link)->getString() === $share);
check('a link is safe in a URL', preg_match('/^[A-Za-z0-9_-]+$/', $link) === 1);
check('the same share gives another link', (new Crypt($share))->getEncoded() !== $link);

$box = sodium_base642bin($link, SODIUM_BASE64_VARIANT_URLSAFE_NO_PADDING);
$opened = 0;
for ($i = 0; $i < strlen($box); $i++) {
    $changed = $box;
    $changed[$i] = chr(ord($changed[$i]) ^ 1);
    $changed = sodium_bin2base64($changed, SODIUM_BASE64_VARIANT_URLSAFE_NO_PADDING);
    $opened += refuses(fn() => Crypt::fromEncoded($changed)) ? 0 : 1;
}
check('a link with any byte changed is refused', $opened === 0);
foreach (['', 'invented', '%%%', substr($link, 0, 20)] as $bad) {
    check("the link '$bad' is refused", refuses(fn() => Crypt::fromEncoded($bad)));
}

Crypt::setEncryptionKey(str_repeat('x', 32));
check('a link sealed with another key is refused', refuses(fn() => Crypt::fromEncoded($link)));
Crypt::setEncryptionKey('');
check('nothing is sealed without a key', refuses(fn() => (new Crypt($share))->getEncoded()));
check('nothing opens without a key', refuses(fn() => Crypt::fromEncoded($link)));
check('a token has 32 letters or digits', preg_match('/^[A-Za-z0-9]{32}$/', Crypt::randomChars()) === 1);

exit($failed ? 1 : 0);
