#! /usr/bin/php
<?php
error_reporting(E_ERROR | E_PARSE);
# only the PasswordHash class is needed here; common.lib.php pulls in
# undefined-constant includes (LIB/INCLUDES) which are fatal Errors on PHP 8.
include('/var/www/html/classes/phpass/PasswordHash.php');
$adminpassword = getenv('ADMIN_PASS');
$hasher = new PasswordHash(8, false);
$password = md5($adminpassword);
$hash = $hasher->HashPassword($password);
# get_magic_quotes_gpc() was removed in PHP 8.0; magic quotes never exist now.
$hash = addslashes($hash);
print($hash);
?>

