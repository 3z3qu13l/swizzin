<?php

namespace Flm\Share;

class Crypt
{

    protected $str;

    protected static $enc_key = '';


    public function __construct($str = null)
    {
        if(is_string($str)) {
            $this->setString($str);
        }
    }

    public function setString(string $str)
    {
        $this->str = $str;
        return $this;
    }

    public function getString()
    {

        return $this->str;
    }

    public function getEncoded()
    {
        return self::encrypt($this->str);
    }

    public static function fromEncoded( $str)
    {
        $decoded = self::decrypt($str);

        if ($decoded === false) {
            throw new \Exception('Invalid encoded data');
        }

        return new self($decoded);
    }

    public static function setEncryptionKey($str)
    {
        self::$enc_key = (string)$str;
    }

    public static function randomChars($length = "32") {

        $chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
        $rnd = '';

        // random_int: rand() can be predicted from the tokens a user sees, and a token opens a share
        for ($i=0; $i<$length; $i++) {
            $rnd .= $chars[random_int(0, strlen($chars) - 1)];
        }

        return $rnd;
    }

    // secretbox takes a 32-byte key: the server key is 32 random characters, a share password any length
    protected static function key()
    {
        // no fallback key: a link sealed with a known key could be forged
        if (self::$enc_key === '') {
            throw new \RuntimeException('No share key set');
        }

        return sodium_crypto_generichash(self::$enc_key, '', SODIUM_CRYPTO_SECRETBOX_KEYBYTES);
    }

    // false for anything this key did not encrypt: a changed byte, a link of the old format, garbage
    public static function decrypt($value = null)
    {
        if (!is_string($value)) {
            return false;
        }

        try {
            $box = sodium_base642bin($value, SODIUM_BASE64_VARIANT_URLSAFE_NO_PADDING);
        } catch (\SodiumException $e) {
            return false;
        }

        if (strlen($box) < SODIUM_CRYPTO_SECRETBOX_NONCEBYTES + SODIUM_CRYPTO_SECRETBOX_MACBYTES) {
            return false;
        }

        return sodium_crypto_secretbox_open(
            substr($box, SODIUM_CRYPTO_SECRETBOX_NONCEBYTES),
            substr($box, 0, SODIUM_CRYPTO_SECRETBOX_NONCEBYTES),
            self::key()
        );
    }

    // URL-safe base64 of a random nonce and the sealed value: the same file shared twice gives two links
    public static function encrypt($value = null)
    {
        if (is_null($value)) {
            return null;
        }

        $nonce = random_bytes(SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);

        return sodium_bin2base64(
            $nonce . sodium_crypto_secretbox($value, $nonce, self::key()),
            SODIUM_BASE64_VARIANT_URLSAFE_NO_PADDING
        );
    }
}
