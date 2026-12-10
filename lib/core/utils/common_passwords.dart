/// Base words of the most common leaked passwords, lowercase, without the
/// digits and symbols people usually add around them. A password whose core
/// is one of these words is weak however long its suffix is.
const Set<String> commonPasswordWords = {
  'password', 'passw', 'pass', 'passwort', 'parol', 'пароль', 'motdepasse',
  'contraseña', 'contrasena', 'senha', 'qwerty', 'qwertz', 'azerty',
  'qwertyuiop', 'asdfgh', 'asdfghjkl', 'zxcvbn', 'zxcvbnm', 'йцукен',
  'qazwsx', 'qweasd', 'qweasdzxc', '1qaz2wsx', 'abc', 'abcd', 'abcdef',
  'admin', 'administrator', 'root', 'user', 'guest', 'test', 'tester',
  'login', 'welcome', 'hello', 'letmein', 'master', 'secret', 'default',
  'changeme', 'access', 'trustno', 'iloveyou', 'loveyou', 'love', 'lovely',
  'princess', 'sunshine', 'shadow', 'monkey', 'dragon', 'football', 'soccer',
  'baseball', 'basketball', 'hockey', 'superman', 'batman', 'spiderman',
  'pokemon', 'starwars', 'michael', 'jordan', 'jennifer', 'jessica',
  'charlie', 'daniel', 'thomas', 'andrew', 'robert', 'ashley', 'nicole',
  'killer', 'hunter', 'ranger', 'buster', 'tigger', 'ginger', 'pepper',
  'cookie', 'cheese', 'chocolate', 'summer', 'winter', 'freedom', 'flower',
  'whatever', 'computer', 'internet', 'samsung', 'google', 'apple',
  'iphone', 'android', 'facebook', 'instagram', 'minecraft', 'fortnite',
  'matrix', 'mustang', 'ferrari', 'harley', 'yankees', 'liverpool',
  'chelsea', 'arsenal', 'barcelona', 'zaq', 'zaq1', 'qwe', 'asd', 'zxc',
  'aaa', 'abc123', 'pass123', 'qwerty123', 'password1', 'admin123',
  'natasha', 'nataha', 'maksim', 'dima', 'sasha', 'masha', 'anna', 'olga',
  'marina', 'svetlana', 'kristina', 'zaraza', 'solnce', 'lubov', 'privet',
  'samurai', 'turtle', 'vault', 'secure', 'security', 'safe', 'family',
};
