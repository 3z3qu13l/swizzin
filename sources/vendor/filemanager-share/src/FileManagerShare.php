<?php

namespace Flm\Share;

use CachedEcho;
use Exception;
use Flm\WebController;
use LFS;
use rCache;
use ReflectionMethod;
use SendFile;

class FileManagerShare extends WebController
{
    const DATA_FILE_EXT = 'dat';
    /**
     * @var array
     */
    public $data = [
        'file' => null,
        'size' => null,
        'created' => null,
        'expire' => null,
        'hasPass' => null,
        'downloads' => null,
        'credentials' => null
    ];

    //private $limits;

    protected $storage;
    /**
     * @var string
     */
    protected $storeDir;


    public function __construct($config)
    {
        parent::__construct($config);

        $this->storage = new rCache('/' . (new \ReflectionClass($this))->getShortName());

        # we need the full path from the storage engine
        $r = new ReflectionMethod('rCache', 'getName');
        $r->setAccessible(true);
        $this->storeDir = substr($r->invoke($this->storage, (object)['hash' => '_']), 0, -1);
        $r->setAccessible(false);

    }

    /**
     * @param $params
     * @return array
     * @throws Exception
     */
    public function add($params)
    {
        $conf = $this->config();
        $duration = (int)$params->duration;
        $password = (string)$params->pass;
        $files = (array)$params->files;

        if ($duration == 0 && intval($conf->limits['duration']) != 0) {
            throw new Exception('FSnolimitoff', 102);
        }

        if (empty($password) && $conf->require_password) {
            throw new Exception('Password is required');
        }

        if ($this->islimited('duration', $duration)) {
            throw new Exception('Invalid duration');
        }

        if ($this->islimited('links', count((array)$this->getShares()) + count($files))) {
            throw new Exception('Link limit reached');
        }

        $token = null;

        foreach ($files as $file) {

            $file = $this->flm->currentDir($file);
            $fpath = $this->flm()->getFsPath($file);

            if (($stat = LFS::stat($fpath)) === FALSE) {
                throw new Exception('Invalid file: ' . $file, 6);
            }

            do {
                $token = self::randomToken();
            } while ($this->read(self::getStoreFile($token)));

            $now = time();
            $this->data = [
                'file' => $file,
                'size' => $stat['size'],
                'created' => $now,
                'expire' => ($duration > 0) ? $now + (3600 * $duration) : 0,
                'hasPass' => !empty($password),
                'downloads' => 0,
                'credentials' => empty($password) ? null : password_hash($password, PASSWORD_DEFAULT)
            ];

            $this->write($token);
        }

        return array_merge($this->show(), ['error' => 0, 'new' => $this->getStoreFile($token)]);
    }

    // random_int: rand() can be predicted from the tokens a user sees, and a token opens a share
    protected static function randomToken(): string
    {
        $chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
        $token = '';
        for ($i = 0; $i < 32; $i++) {
            $token .= $chars[random_int(0, strlen($chars) - 1)];
        }

        return $token;
    }

    public function islimited($name, $cur)
    {
        $conf = $this->config()->limits;
        return ($conf[$name]) ? (($cur <= $conf[$name]) ? false : true) : false;
    }

    public function getShares(): array
    {
        $files = glob($this->storeDir . "*.{" . self::DATA_FILE_EXT . "}", GLOB_BRACE);

        $r = [];

        // whose share it is, for nginx: written by swizzin
        $owner = trim((string) file_get_contents(\FileUtil::getConfFile('share.id')));

        foreach ($files as $filepath) {

            $entry = $this->read(basename($filepath));
            unset($entry->credentials);

            $r[$owner . '-' . pathinfo($filepath, PATHINFO_FILENAME)] = $entry;
        }

        return $r;
    }

    public function config()
    {
        return (object)$this->config['share'];
    }

    public function read($file)
    {
        $result = (object)['hash' => $file];
        $ret = $this->storage->get($result);

        return $ret ? $result : $ret;
    }

    public static function getStoreFile($token, $ext = self::DATA_FILE_EXT)
    {
        return $token . '.' . $ext;
    }

    protected function write($token = null)
    {
        $data = $this->data;
        if ($token != null) {
            $data = array_merge($data, ['hash' => $this->getStoreFile($token)]);
        }

        return $this->storage->set((object)$data);
    }

    public function show()
    {
        $shares = $this->getShares();

        return ['list' => $shares];
    }

    public function downloadShare($token)
    {
        if (!$this->load($token)) {
            $this->showNotFound();
        }

        if ($this->isExpired()) {
            header("HTTP/1.1 410 Gone");
            CachedEcho::send('File has expired');
        }

        if ($this->data['hasPass']) {

            $postPassword = isset($_POST['pw']) ? (string)$_POST['pw'] : '';

            if (!strlen($postPassword)) {
                $this->showPasswordForm();
            } else if (!$this->isValidPassword($postPassword)) {
                // invalid pass
                $this->showPasswordForm(true);
            }
        }

        $fpath = $this->flm()->getFsPath($this->data['file']);

        if (!LFS::is_file($fpath) || !LFS::is_readable($fpath)) {
            $this->showNotFound();
        }
        // counted before it is sent: written after, a share deleted meanwhile came back
        $this->data['downloads']++;
        $this->write();
        // stops with the visitor, who would else hold a PHP process until the whole file was read
        SendFile::send($fpath);

        exit;
    }

    public function load($token)
    {
        $file = self::getStoreFile($token);
        $fileData = $this->read($file);

        if ($fileData !== false) {
            $this->data = (array)$fileData;
        }

        return ($fileData !== false);
    }

    public function showNotFound($file = null)
    {
        if (is_null($file)) {
            $file = $this->data['file'];
        }
        header("HTTP/1.1 404 Not Found");
        CachedEcho::send(
            'File not found' . (is_null($file) ? '' : ': ' . htmlspecialchars(basename($file))),
            "text/html"
        );
    }

    public function isExpired($share = null): bool
    {
        if ($share == null) {
            $share = $this->data;
        }
        $share = (array)$share;
        return $share['expire'] !== 0 && (time() >= $share['expire']);
    }

    public function showPasswordForm($withError = false)
    {
        if ($withError) {
            header("HTTP/1.1 403 Forbidden");
        }
        CachedEcho::send(include(__DIR__ . '/../views/password-form.php'), "text/html");
    }

    public function isValidPassword($pass)
    {
        return is_string($this->data['credentials'] ?? null) && password_verify($pass, $this->data['credentials']);
    }

    public function del($input)
    {
        $items = $input->entries;

        if (empty($items)) {
            die('Invalid link id');
        }

        foreach ($items as $id) {
            // a share file name only: rCache would unlink any path it is given
            if (!is_string($id) || !preg_match('/^[A-Za-z0-9]{32}\.' . self::DATA_FILE_EXT . '$/', $id)) {
                die('Invalid link id');
            }
            $item = (object)['hash' => $id];
            $this->storage->remove($item);
        }

        return array_merge($this->show(), ['error' => 0]);
    }

}
