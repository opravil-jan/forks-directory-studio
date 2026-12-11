// Test fixture for tools/i18n/CheckMessages.java (Apache License 2.0).
package org.demo.rb;

import java.util.ResourceBundle;

public class Messages
{
    private static final String BUNDLE_NAME = "org.demo.rb.messages"; //$NON-NLS-1$
    private static final ResourceBundle RESOURCE_BUNDLE = ResourceBundle.getBundle( BUNDLE_NAME );

    public static String getString( String key )
    {
        return RESOURCE_BUNDLE.getString( key );
    }
}
