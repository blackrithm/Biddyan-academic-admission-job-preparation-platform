BEGIN;

ALTER TABLE learning_content
  DROP CONSTRAINT IF EXISTS learning_content_kind_check;

ALTER TABLE learning_content
  ADD CONSTRAINT learning_content_kind_check
  CHECK (kind IN (
    'current_affair',
    'grammar',
    'photo_card',
    'math_trick',
    'vocabulary',
    'english_booster',
    'translation'
  ));

ALTER TABLE learning_content
  ADD COLUMN IF NOT EXISTS metadata JSONB NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE learning_content
  ADD COLUMN IF NOT EXISTS image_urls JSONB NOT NULL DEFAULT '[]'::jsonb;

UPDATE learning_content
SET image_urls = jsonb_build_array(image_url)
WHERE image_url IS NOT NULL AND image_urls = '[]'::jsonb;

CREATE TABLE IF NOT EXISTS learning_content_topics (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  kind TEXT NOT NULL CHECK (kind IN (
    'current_affair',
    'grammar',
    'photo_card',
    'math_trick',
    'vocabulary',
    'english_booster',
    'translation'
  )),
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (kind, name)
);

INSERT INTO learning_content (kind, topic, title, summary, content, metadata)
SELECT seed.kind, seed.topic, seed.title, seed.summary, seed.content,
       seed.metadata::jsonb
FROM (VALUES
  ('vocabulary', 'A', 'Abandon', 'ত্যাগ করা', 'They had to abandon the old plan.', '{"synonyms":"leave, forsake","antonyms":"keep"}'),
  ('vocabulary', 'B', 'Benevolent', 'দয়ালু, পরোপকারী', 'The benevolent teacher helped every student.', '{"synonyms":"kind, charitable","antonyms":"cruel"}'),
  ('vocabulary', 'C', 'Candid', 'খোলামেলা, অকপট', 'She gave a candid answer.', '{"synonyms":"frank, honest","antonyms":"evasive"}'),
  ('vocabulary', 'D', 'Diligent', 'পরিশ্রমী, অধ্যবসায়ী', 'A diligent learner practices every day.', '{"synonyms":"hardworking, industrious","antonyms":"lazy"}'),
  ('vocabulary', 'E', 'Eloquent', 'বাগ্মী, প্রাঞ্জল', 'He delivered an eloquent speech.', '{"synonyms":"articulate, expressive","antonyms":"inarticulate"}'),
  ('vocabulary', 'F', 'Frugal', 'মিতব্যয়ী', 'A frugal household avoids unnecessary spending.', '{"synonyms":"thrifty, economical","antonyms":"wasteful"}'),
  ('vocabulary', 'G', 'Generous', 'উদার', 'The generous neighbour shared their food.', '{"synonyms":"giving, charitable","antonyms":"selfish"}'),
  ('vocabulary', 'H', 'Humble', 'বিনয়ী', 'Despite her success, she remained humble.', '{"synonyms":"modest, unassuming","antonyms":"arrogant"}'),
  ('vocabulary', 'I', 'Inevitable', 'অনিবার্য', 'Change is inevitable in a growing society.', '{"synonyms":"unavoidable, certain","antonyms":"avoidable"}'),
  ('vocabulary', 'J', 'Judicious', 'বিচক্ষণ, সুবিবেচক', 'The officer made a judicious decision.', '{"synonyms":"wise, sensible","antonyms":"foolish"}'),
  ('vocabulary', 'K', 'Keen', 'তীক্ষ্ণ, আগ্রহী', 'She has a keen interest in literature.', '{"synonyms":"eager, perceptive","antonyms":"indifferent"}'),
  ('vocabulary', 'L', 'Lucid', 'সুস্পষ্ট, সহজবোধ্য', 'The guide gave a lucid explanation.', '{"synonyms":"clear, intelligible","antonyms":"confusing"}'),
  ('vocabulary', 'M', 'Meticulous', 'খুঁটিনাটিতে যত্নশীল', 'He kept meticulous records of the project.', '{"synonyms":"careful, precise","antonyms":"careless"}'),
  ('vocabulary', 'N', 'Novice', 'নবীন, শিক্ষানবিশ', 'The novice asked for guidance.', '{"synonyms":"beginner, learner","antonyms":"expert"}'),
  ('vocabulary', 'O', 'Obsolete', 'সেকেলে, অচল', 'The obsolete machine was replaced.', '{"synonyms":"outdated, antiquated","antonyms":"modern"}'),
  ('vocabulary', 'P', 'Prudent', 'সতর্ক, বিচক্ষণ', 'It is prudent to check the facts first.', '{"synonyms":"cautious, wise","antonyms":"reckless"}'),
  ('vocabulary', 'Q', 'Quaint', 'সুন্দর ও পুরোনো ধাঁচের', 'They stayed in a quaint village home.', '{"synonyms":"charming, picturesque","antonyms":"ordinary"}'),
  ('vocabulary', 'R', 'Resilient', 'ঘুরে দাঁড়াতে সক্ষম', 'The resilient community recovered quickly.', '{"synonyms":"adaptable, hardy","antonyms":"fragile"}'),
  ('vocabulary', 'S', 'Scrutinize', 'খুঁটিয়ে পরীক্ষা করা', 'Please scrutinize the report before signing.', '{"synonyms":"inspect, examine","antonyms":"overlook"}'),
  ('vocabulary', 'T', 'Tenacious', 'দৃঢ়প্রতিজ্ঞ', 'Her tenacious effort led to success.', '{"synonyms":"persistent, determined","antonyms":"yielding"}'),
  ('vocabulary', 'U', 'Ubiquitous', 'সর্বত্র বিদ্যমান', 'Mobile phones are ubiquitous today.', '{"synonyms":"omnipresent, widespread","antonyms":"rare"}'),
  ('vocabulary', 'V', 'Valiant', 'সাহসী, বীরত্বপূর্ণ', 'The valiant firefighter entered the building.', '{"synonyms":"brave, courageous","antonyms":"cowardly"}'),
  ('vocabulary', 'W', 'Wary', 'সতর্ক, সাবধান', 'Be wary of messages from unknown sources.', '{"synonyms":"cautious, watchful","antonyms":"trusting"}'),
  ('vocabulary', 'X', 'Xenial', 'অতিথিপরায়ণ', 'The xenial host welcomed every guest.', '{"synonyms":"hospitable, welcoming","antonyms":"unfriendly"}'),
  ('vocabulary', 'Y', 'Yearn', 'আকুলভাবে কামনা করা', 'Many students yearn for a better future.', '{"synonyms":"long, desire","antonyms":"dislike"}'),
  ('vocabulary', 'Z', 'Zealous', 'উৎসাহী, একনিষ্ঠ', 'The zealous volunteers cleaned the park.', '{"synonyms":"enthusiastic, devoted","antonyms":"apathetic"}'),
  ('english_booster', 'Parts of Speech', 'Find the adjective', 'careful', 'The careful student checked every answer.', '{"explanation":"An adjective describes a noun."}'),
  ('english_booster', 'Parts of Speech', 'Find the pronoun', 'They', 'They completed the assignment on time.', '{"explanation":"A pronoun is used in place of a noun."}'),
  ('english_booster', 'Tense', 'Choose the correct verb', 'goes', 'She ___ to class every morning.', '{"explanation":"Use the simple present for habits."}'),
  ('english_booster', 'Tense', 'Identify the tense', 'Present perfect', 'They have finished their work.', '{"explanation":"Have + past participle forms the present perfect."}'),
  ('english_booster', 'Verb', 'Choose the correct form', 'flew', 'The birds ___ across the sky.', '{"explanation":"Flew is the past form of fly."}'),
  ('english_booster', 'Verb', 'Identify the verb', 'builds', 'Honesty builds trust.', '{"explanation":"The verb tells what the subject does."}'),
  ('english_booster', 'Adverb', 'Find the adverb', 'carefully', 'The team worked carefully.', '{"explanation":"Carefully describes how the team worked."}'),
  ('english_booster', 'Degree', 'Change to comparative degree', 'This road is wider.', 'This road is wide.', '{"explanation":"Add -er to form the comparative of wide."}'),
  ('english_booster', 'Degree', 'Change to superlative degree', 'Rina is the tallest.', 'Rina is taller than Mina.', '{"explanation":"The superlative compares one with a whole group."}'),
  ('english_booster', 'Voice', 'Change to passive voice', 'The task was completed by the students.', 'The students completed the task.', '{"explanation":"Object + be verb + past participle forms the passive."}'),
  ('english_booster', 'Voice', 'Change to active voice', 'Sara wrote the letter.', 'The letter was written by Sara.', '{"explanation":"Make the doer the subject in active voice."}'),
  ('english_booster', 'Preposition', 'Choose the correct preposition', 'at', 'The meeting starts ___ nine.', '{"explanation":"Use at with a specific clock time."}'),
  ('english_booster', 'Articles', 'Choose the correct article', 'an', 'He is ___ honest officer.', '{"explanation":"Use an before a vowel sound."}'),
  ('english_booster', 'Phrase & Idioms', 'A blessing in disguise', 'Something good that seemed bad at first', 'What does “a blessing in disguise” mean?', '{"explanation":"Example: Missing the bus was a blessing in disguise; I met an old friend."}'),
  ('english_booster', 'Phrase & Idioms', 'Break the ice', 'To make people feel more comfortable', 'What does “break the ice” mean?', '{"explanation":"Example: The host told a story to break the ice."}'),
  ('english_booster', 'Phrase & Idioms', 'Once in a blue moon', 'Very rarely', 'What does “once in a blue moon” mean?', '{"explanation":"Example: We eat out once in a blue moon."}'),
  ('english_booster', 'Phrase & Idioms', 'A piece of cake', 'Something very easy', 'What does “a piece of cake” mean?', '{"explanation":"Example: The first exercise was a piece of cake."}'),
  ('translation', 'প্রবাদ ও নীতিবাক্য', 'পরিশ্রম সৌভাগ্যের প্রসূতি।', '', 'Hard work is the key to success.', '{}'),
  ('translation', 'প্রবাদ ও নীতিবাক্য', 'সততাই সর্বোৎকৃষ্ট পন্থা।', '', 'Honesty is the best policy.', '{}'),
  ('translation', 'বাংলাদেশ', 'বাংলাদেশ একটি নদীমাতৃক দেশ।', '', 'Bangladesh is a riverine country.', '{}'),
  ('translation', 'প্রবাদ ও নীতিবাক্য', 'সময় ও স্রোত কারও জন্য অপেক্ষা করে না।', '', 'Time and tide wait for none.', '{}'),
  ('translation', 'পরিবেশ', 'আমাদের পরিবেশ রক্ষা করা উচিত।', '', 'We should protect our environment.', '{}'),
  ('translation', 'দৈনন্দিন জীবন', 'সে প্রতিদিন সকালে বই পড়ে।', '', 'She reads a book every morning.', '{}'),
  ('translation', 'প্রবাদ ও নীতিবাক্য', 'একতাই বল।', '', 'Unity is strength.', '{}'),
  ('translation', 'শিক্ষা', 'শিক্ষা জাতির মেরুদণ্ড।', '', 'Education is the backbone of a nation.', '{}')
) AS seed(kind, topic, title, summary, content, metadata)
WHERE NOT EXISTS (
  SELECT 1
  FROM learning_content existing
  WHERE existing.kind = seed.kind
    AND existing.topic = seed.topic
    AND existing.title = seed.title
);

  INSERT INTO learning_content_topics (kind, name)
  SELECT DISTINCT kind, topic
  FROM learning_content
  WHERE btrim(topic) <> ''
  ON CONFLICT (kind, name) DO NOTHING;

COMMIT;
